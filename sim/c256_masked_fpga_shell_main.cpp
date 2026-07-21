#include "Vc256_masked_fpga_shell.h"
#include "verilated.h"

#include <array>
#include <cstdint>
#include <iostream>

using Word = std::array<std::uint32_t, 8>;

static void tick(Vc256_masked_fpga_shell& dut) {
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
static Word get_word(const Wide& source) {
    Word word{};
    for (unsigned index = 0; index < word.size(); ++index) {
        word[index] = source[index];
    }
    return word;
}

static std::uint8_t get_byte(const Word& word, unsigned index) {
    return static_cast<std::uint8_t>(
        word[index / 4] >> ((index % 4) * 8));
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

static bool is_zero(const Word& word) {
    for (const auto limb : word) {
        if (limb != 0) return false;
    }
    return true;
}

static void reset(Vc256_masked_fpga_shell& dut) {
    dut.rst_ni = 0;
    dut.secure_wipe_i = 0;
    dut.instruction_valid_i = 0;
    dut.instruction_i = 0;
    dut.provision_start_valid_i = 0;
    dut.provision_addr_i = 0;
    dut.provision_abort_i = 0;
    dut.provision_byte_valid_i = 0;
    dut.provision_share0_byte_i = 0;
    dut.provision_share1_byte_i = 0;
    dut.random_byte_valid_i = 0;
    dut.random_byte_i = 0;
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

static bool start_provision(Vc256_masked_fpga_shell& dut,
                            unsigned address) {
    dut.provision_start_valid_i = 1;
    dut.provision_addr_i = address;
    dut.eval();
    if (!dut.provision_start_ready_o) return false;
    tick(dut);
    dut.provision_start_valid_i = 0;
    dut.eval();
    return dut.verify_provision_active_o &&
           dut.verify_provision_addr_o == address;
}

static bool send_provision_bytes(Vc256_masked_fpga_shell& dut,
                                 const Word& share0,
                                 const Word& share1) {
    dut.provision_byte_valid_i = 1;
    for (unsigned index = 0; index < 32; ++index) {
        dut.provision_share0_byte_i = get_byte(share0, index);
        dut.provision_share1_byte_i = get_byte(share1, index);
        dut.eval();
        if (!dut.provision_byte_ready_o) return false;
        tick(dut);
    }
    dut.provision_byte_valid_i = 0;
    dut.eval();
    if (!dut.verify_provision_word_valid_o) return false;

    // The completed pair is committed atomically on the following edge.
    tick(dut);
    return !dut.verify_provision_active_o &&
           !dut.verify_provision_word_valid_o &&
           is_zero(get_word(dut.verify_provision_share0_buffer_o)) &&
           is_zero(get_word(dut.verify_provision_share1_buffer_o));
}

static bool provision(Vc256_masked_fpga_shell& dut, unsigned address,
                      const Word& share0, const Word& share1) {
    if (!start_provision(dut, address) ||
        !send_provision_bytes(dut, share0, share1)) {
        return false;
    }
    dut.verify_register_addr_i = address;
    dut.eval();
    return get_word(dut.verify_share0_data_o) == share0 &&
           get_word(dut.verify_share1_data_o) == share1;
}

static bool send_random_word(Vc256_masked_fpga_shell& dut,
                             const Word& random) {
    dut.random_byte_valid_i = 1;
    for (unsigned index = 0; index < 32; ++index) {
        dut.random_byte_i = get_byte(random, index);
        dut.eval();
        if (!dut.random_byte_ready_o) return false;
        tick(dut);
    }
    dut.random_byte_valid_i = 0;
    dut.eval();
    return dut.verify_random_word_valid_o &&
           get_word(dut.verify_random_buffer_o) == random;
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_masked_fpga_shell dut;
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

    // An aborted partial frame must erase both share staging registers.
    if (!start_provision(dut, 3)) return 1;
    dut.provision_byte_valid_i = 1;
    for (unsigned index = 0; index < 7; ++index) {
        dut.provision_share0_byte_i = get_byte(a0, index);
        dut.provision_share1_byte_i = get_byte(a1, index);
        dut.eval();
        if (!dut.provision_byte_ready_o) return 2;
        tick(dut);
    }
    dut.provision_byte_valid_i = 0;
    if (dut.verify_provision_byte_count_o != 7 ||
        is_zero(get_word(dut.verify_provision_share0_buffer_o)) ||
        is_zero(get_word(dut.verify_provision_share1_buffer_o))) {
        return 3;
    }
    dut.provision_abort_i = 1;
    tick(dut);
    dut.provision_abort_i = 0;
    dut.eval();
    if (dut.verify_provision_active_o ||
        dut.verify_provision_byte_count_o != 0 ||
        !is_zero(get_word(dut.verify_provision_share0_buffer_o)) ||
        !is_zero(get_word(dut.verify_provision_share1_buffer_o))) {
        return 4;
    }

    // Starting a frame wins over a simultaneously offered instruction.
    dut.instruction_valid_i = 1;
    dut.instruction_i = encode(0x00);
    dut.provision_start_valid_i = 1;
    dut.provision_addr_i = 1;
    dut.eval();
    if (dut.instruction_ready_o || !dut.provision_start_ready_o) return 5;
    tick(dut);
    dut.provision_start_valid_i = 0;
    if (dut.pc_o != 0 || !dut.verify_provision_active_o) return 6;
    dut.provision_byte_valid_i = 1;
    dut.provision_share0_byte_i = get_byte(a0, 0);
    dut.provision_share1_byte_i = get_byte(a1, 0);
    dut.eval();
    if (dut.instruction_ready_o || !dut.provision_byte_ready_o) return 7;
    tick(dut);
    dut.instruction_valid_i = 0;
    dut.provision_byte_valid_i = 0;
    for (unsigned index = 1; index < 32; ++index) {
        dut.provision_byte_valid_i = 1;
        dut.provision_share0_byte_i = get_byte(a0, index);
        dut.provision_share1_byte_i = get_byte(a1, index);
        dut.eval();
        if (!dut.provision_byte_ready_o) return 8;
        tick(dut);
    }
    dut.provision_byte_valid_i = 0;
    tick(dut);
    dut.verify_register_addr_i = 1;
    dut.eval();
    if (get_word(dut.verify_share0_data_o) != a0 ||
        get_word(dut.verify_share1_data_o) != a1) {
        return 9;
    }
    if (!provision(dut, 2, b0, b1)) return 10;

    dut.instruction_valid_i = 1;
    dut.instruction_i = encode(0x01, 3, 1, 2);
    dut.eval();
    if (!dut.instruction_ready_o) return 11;
    tick(dut);
    dut.instruction_valid_i = 0;
    dut.verify_register_addr_i = 3;
    dut.eval();
    if (!dut.retire_o ||
        get_word(dut.verify_share0_data_o) != bit_xor(a0, b0) ||
        get_word(dut.verify_share1_data_o) != bit_xor(a1, b1)) {
        return 12;
    }

    const Word fresh_random = {0x31415926, 0x53589793, 0x23846264, 0x33832795,
                               0x02884197, 0x16939937, 0x51058209, 0x74944592};
    if (!send_random_word(dut, fresh_random)) return 13;
    dut.instruction_valid_i = 1;
    dut.instruction_i = encode(0x02, 4, 1, 2);
    dut.eval();
    if (!dut.instruction_ready_o) return 14;
    tick(dut);
    dut.instruction_valid_i = 0;
    if (dut.verify_random_word_valid_o ||
        !is_zero(get_word(dut.verify_random_buffer_o))) {
        return 15;
    }

    // A new provisioning frame cannot begin while the core is retiring the
    // deferred AND. Keeping valid asserted accepts it as soon as the core is
    // idle, without racing the nonlinear writeback.
    dut.provision_start_valid_i = 1;
    dut.provision_addr_i = 6;
    dut.eval();
    if (dut.provision_start_ready_o) return 16;
    tick(dut);
    const Word expected_and0 = bit_xor(bit_and(a0, b0), fresh_random);
    const Word expected_and1 =
        bit_xor(bit_xor(fresh_random, bit_and(a0, b1)),
                bit_xor(bit_and(a1, b0), bit_and(a1, b1)));
    dut.verify_register_addr_i = 4;
    dut.eval();
    if (!dut.retire_o || !dut.provision_start_ready_o ||
        get_word(dut.verify_share0_data_o) != expected_and0 ||
        get_word(dut.verify_share1_data_o) != expected_and1) {
        return 17;
    }
    tick(dut);
    dut.provision_start_valid_i = 0;
    dut.eval();
    if (!dut.verify_provision_active_o ||
        dut.verify_provision_addr_o != 6) {
        return 18;
    }
    dut.provision_abort_i = 1;
    tick(dut);
    dut.provision_abort_i = 0;
    dut.eval();
    if (dut.verify_provision_active_o) return 19;

    // Explicit wipe clears incomplete provisioning and entropy frames.
    if (!start_provision(dut, 5)) return 20;
    for (unsigned index = 0; index < 3; ++index) {
        dut.provision_byte_valid_i = 1;
        dut.provision_share0_byte_i = get_byte(a0, index);
        dut.provision_share1_byte_i = get_byte(a1, index);
        dut.random_byte_valid_i = 1;
        dut.random_byte_i = get_byte(fresh_random, index);
        dut.eval();
        if (!dut.provision_byte_ready_o || !dut.random_byte_ready_o) return 21;
        tick(dut);
    }
    dut.provision_byte_valid_i = 0;
    dut.random_byte_valid_i = 0;
    dut.secure_wipe_i = 1;
    tick(dut);
    dut.secure_wipe_i = 0;
    dut.eval();
    if (dut.verify_provision_active_o ||
        dut.verify_provision_byte_count_o != 0 ||
        dut.verify_random_byte_count_o != 0 ||
        !is_zero(get_word(dut.verify_provision_share0_buffer_o)) ||
        !is_zero(get_word(dut.verify_provision_share1_buffer_o)) ||
        !is_zero(get_word(dut.verify_random_buffer_o)) ||
        !dut.wipe_busy_o) {
        return 22;
    }
    unsigned wipe_cycles = 1;
    while (dut.wipe_busy_o) {
        tick(dut);
        if (++wipe_cycles > 32) return 23;
    }
    if (wipe_cycles != 32 || !dut.wipe_done_o) return 24;

    // An automatic fault blocks ingress immediately and erases staged entropy
    // on the next rising edge after the terminal status becomes observable.
    reset(dut);
    dut.random_byte_valid_i = 1;
    for (unsigned index = 0; index < 4; ++index) {
        dut.random_byte_i = get_byte(fresh_random, index);
        dut.eval();
        if (!dut.random_byte_ready_o) return 25;
        tick(dut);
    }
    dut.random_byte_valid_i = 0;
    dut.instruction_valid_i = 1;
    dut.instruction_i = encode(0x03);
    dut.eval();
    if (!dut.instruction_ready_o) return 26;
    tick(dut);
    dut.instruction_valid_i = 0;
    dut.eval();
    if (!dut.fault_o || !dut.wipe_busy_o || dut.random_byte_ready_o) return 27;
    tick(dut);
    if (dut.verify_random_byte_count_o != 0 ||
        dut.verify_random_word_valid_o ||
        !is_zero(get_word(dut.verify_random_buffer_o))) {
        return 28;
    }

    dut.final();
    std::cout
        << "masked FPGA shell: idle-gated paired byte provisioning, entropy, "
           "abort, fault, and wipe passed\n";
    return 0;
}
