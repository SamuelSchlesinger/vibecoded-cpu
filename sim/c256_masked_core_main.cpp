#include "Vc256_masked_core.h"
#include "verilated.h"

#include <array>
#include <cstdint>
#include <iostream>

using Word = std::array<std::uint32_t, 8>;

static void tick(Vc256_masked_core& dut) {
    dut.clk_i = 0;
    dut.eval();
    dut.clk_i = 1;
    dut.eval();
}

static std::uint32_t encode(unsigned opcode, unsigned rd = 0,
                            unsigned rs1 = 0, unsigned rs2 = 0,
                            unsigned immediate = 0) {
    return (opcode << 26) | (rd << 21) | (rs1 << 16) | (rs2 << 11) |
           immediate;
}

template <typename Wide>
static void set_word(Wide& destination, const Word& word) {
    for (unsigned index = 0; index < word.size(); ++index) {
        destination[index] = word[index];
    }
}

template <typename Wide>
static Word get_word(const Wide& source) {
    Word word{};
    for (unsigned index = 0; index < word.size(); ++index) {
        word[index] = source[index];
    }
    return word;
}

static Word bit_xor(const Word& lhs, const Word& rhs) {
    Word result{};
    for (unsigned index = 0; index < result.size(); ++index) {
        result[index] = lhs[index] ^ rhs[index];
    }
    return result;
}

static Word bit_and(const Word& lhs, const Word& rhs) {
    Word result{};
    for (unsigned index = 0; index < result.size(); ++index) {
        result[index] = lhs[index] & rhs[index];
    }
    return result;
}

static Word bit_not(const Word& value) {
    Word result{};
    for (unsigned index = 0; index < result.size(); ++index) {
        result[index] = ~value[index];
    }
    return result;
}

static Word rotate_left_32(const Word& value) {
    Word result{};
    for (unsigned index = 0; index < result.size(); ++index) {
        result[index] = value[(index + 7) % 8];
    }
    return result;
}

static Word rotate_right_32(const Word& value) {
    Word result{};
    for (unsigned index = 0; index < result.size(); ++index) {
        result[index] = value[(index + 1) % 8];
    }
    return result;
}

static bool verify_register(Vc256_masked_core& dut, unsigned address,
                            const Word& share0, const Word& share1) {
    dut.verify_register_addr_i = address;
    dut.eval();
    return get_word(dut.verify_share0_data_o) == share0 &&
           get_word(dut.verify_share1_data_o) == share1;
}

static bool register_is_zero(Vc256_masked_core& dut, unsigned address) {
    return verify_register(dut, address, Word{}, Word{}) &&
           dut.verify_share0_check_o == 0 && dut.verify_share1_check_o == 0;
}

static void reset(Vc256_masked_core& dut) {
    dut.rst_ni = 0;
    dut.secure_wipe_i = 0;
    dut.instruction_valid_i = 0;
    dut.instruction_i = 0;
    dut.provision_valid_i = 0;
    dut.provision_addr_i = 0;
    set_word(dut.provision_share0_i, Word{});
    set_word(dut.provision_share1_i, Word{});
    dut.random_valid_i = 0;
    set_word(dut.random_i, Word{});
    dut.verify_register_addr_i = 0;
    dut.verify_corrupt_valid_i = 0;
    dut.verify_corrupt_share_i = 0;
    dut.verify_corrupt_register_i = 0;
    dut.verify_corrupt_bit_i = 0;
    tick(dut);
    tick(dut);
    dut.rst_ni = 1;
    dut.eval();
}

static bool provision(Vc256_masked_core& dut, unsigned address,
                      const Word& share0, const Word& share1) {
    dut.provision_addr_i = address;
    set_word(dut.provision_share0_i, share0);
    set_word(dut.provision_share1_i, share1);
    dut.provision_valid_i = 1;
    dut.eval();
    if (!dut.provision_ready_o) return false;
    tick(dut);
    dut.provision_valid_i = 0;
    dut.eval();
    return verify_register(dut, address, share0, share1);
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_masked_core dut;
    reset(dut);

    const Word secret_a = {0x01234567, 0x89abcdef, 0x0f1e2d3c, 0x4b5a6978,
                           0x88776655, 0x44332211, 0xdeadbeef, 0xcafebabe};
    const Word secret_b = {0xfedcba98, 0x76543210, 0xf0e1d2c3, 0xb4a59687,
                           0x11223344, 0x55667788, 0x13579bdf, 0x2468ace0};
    const Word mask_a = {0xa5a5a5a5, 0x5a5a5a5a, 0x33333333, 0xcccccccc,
                         0x96969696, 0x69696969, 0xaa55aa55, 0x55aa55aa};
    const Word mask_b = {0x0badf00d, 0x12345678, 0x87654321, 0x55aa33cc,
                         0x13572468, 0xabcdef01, 0x10203040, 0x50607080};
    const Word a0 = mask_a;
    const Word a1 = bit_xor(mask_a, secret_a);
    const Word b0 = mask_b;
    const Word b1 = bit_xor(mask_b, secret_b);

    if (!provision(dut, 1, a0, a1) || !provision(dut, 2, b0, b1)) return 1;

    dut.instruction_valid_i = 1;
    dut.instruction_i = encode(0x01, 3, 1, 2);
    dut.eval();
    if (!dut.instruction_ready_o) return 2;
    tick(dut);
    if (!dut.retire_o || dut.pc_o != 4 || dut.instruction_count_o != 1 ||
        !verify_register(dut, 3, bit_xor(a0, b0), bit_xor(a1, b1))) {
        return 3;
    }

    dut.instruction_i = encode(0x04, 4, 1);
    tick(dut);
    if (!dut.retire_o || dut.pc_o != 8 || dut.instruction_count_o != 2 ||
        !verify_register(dut, 4, bit_not(a0), a1)) {
        return 4;
    }

    dut.instruction_i = encode(0x10, 5, 1, 0, 32);
    tick(dut);
    if (!dut.retire_o || dut.pc_o != 12 || dut.instruction_count_o != 3 ||
        !verify_register(dut, 5, rotate_left_32(a0), rotate_left_32(a1))) {
        return 5;
    }

    dut.instruction_i = encode(0x11, 6, 5, 0, 32);
    tick(dut);
    if (!dut.retire_o || dut.pc_o != 16 || dut.instruction_count_o != 4 ||
        !verify_register(dut, 6, a0, a1)) {
        return 6;
    }

    const Word fresh_random = {0x31415926, 0x53589793, 0x23846264, 0x33832795,
                               0x02884197, 0x16939937, 0x51058209, 0x74944592};
    dut.instruction_i = encode(0x02, 7, 1, 2);
    dut.random_valid_i = 0;
    dut.eval();
    if (dut.instruction_ready_o || !dut.random_ready_o) return 7;
    tick(dut);
    if (dut.retire_o || dut.pc_o != 16 || dut.instruction_count_o != 4) return 8;

    set_word(dut.random_i, fresh_random);
    dut.random_valid_i = 1;
    dut.eval();
    if (!dut.instruction_ready_o || !dut.random_ready_o) return 9;
    tick(dut);
    if (dut.retire_o || dut.pc_o != 16 || dut.instruction_count_o != 4) return 10;

    dut.instruction_valid_i = 0;
    dut.random_valid_i = 0;
    tick(dut);
    const Word p00 = bit_and(a0, b0);
    const Word p01 = bit_and(a0, b1);
    const Word p10 = bit_and(a1, b0);
    const Word p11 = bit_and(a1, b1);
    const Word expected_and0 = bit_xor(p00, fresh_random);
    const Word expected_and1 = bit_xor(bit_xor(fresh_random, p01),
                                       bit_xor(p10, p11));
    if (!dut.retire_o || dut.pc_o != 20 || dut.instruction_count_o != 5 ||
        !verify_register(dut, 7, expected_and0, expected_and1) ||
        bit_xor(expected_and0, expected_and1) != bit_and(secret_a, secret_b)) {
        return 11;
    }

    dut.instruction_valid_i = 1;
    dut.instruction_i = encode(0x3f);
    tick(dut);
    if (!dut.retire_o || !dut.halted_o || dut.fault_o || dut.pc_o != 24 ||
        dut.instruction_count_o != 6) {
        return 12;
    }

    reset(dut);
    if (!provision(dut, 1, a0, a1)) return 13;
    dut.verify_corrupt_share_i = 1;
    dut.verify_corrupt_register_i = 1;
    dut.verify_corrupt_bit_i = 42;
    dut.verify_corrupt_valid_i = 1;
    tick(dut);
    dut.verify_corrupt_valid_i = 0;
    dut.instruction_valid_i = 1;
    dut.instruction_i = encode(0x01, 2, 1, 1);
    dut.eval();
    if (!dut.instruction_ready_o) return 14;
    tick(dut);
    if (!dut.fault_o || dut.retire_o || dut.pc_o != 0 ||
        dut.instruction_count_o != 0 || !dut.wipe_busy_o) {
        return 15;
    }
    unsigned wipe_cycles = 1;
    dut.instruction_valid_i = 0;
    while (dut.wipe_busy_o) {
        tick(dut);
        if (++wipe_cycles > 32) return 16;
    }
    if (wipe_cycles != 32 || !dut.wipe_done_o) return 17;
    for (unsigned address = 0; address < 32; ++address) {
        if (!register_is_zero(dut, address)) return 18;
    }

    dut.final();
    std::cout << "masked core: linear ops, entropy-stalled AND, and fault wipe passed\n";
    return 0;
}
