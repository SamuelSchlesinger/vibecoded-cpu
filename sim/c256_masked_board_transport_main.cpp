#include "Vc256_masked_board_transport.h"
#include "verilated.h"

#include <array>
#include <cstdint>
#include <iostream>

using Word = std::array<std::uint32_t, 8>;

static constexpr std::uint8_t kInstruction = 0x01;
static constexpr std::uint8_t kProvisionStart = 0x02;
static constexpr std::uint8_t kProvisionAbort = 0x03;
static constexpr std::uint8_t kSecureWipe = 0x04;
static constexpr std::uint8_t kReadStatus = 0x80;
static constexpr std::uint8_t kReadPc = 0x81;
static constexpr std::uint8_t kReadInstructionCount = 0x82;

static void tick(Vc256_masked_board_transport& dut) {
    dut.clk_i = 0;
    dut.eval();
    dut.clk_i = 1;
    dut.eval();
}

static void reset(Vc256_masked_board_transport& dut) {
    dut.rst_ni = 0;
    dut.request_valid_i = 0;
    dut.request_byte_i = 0;
    dut.response_ready_i = 0;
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

static bool send_request_byte(Vc256_masked_board_transport& dut,
                              std::uint8_t byte) {
    dut.request_byte_i = byte;
    dut.request_valid_i = 1;
    dut.eval();
    if (!dut.request_ready_o) return false;
    tick(dut);
    dut.request_valid_i = 0;
    dut.eval();
    return true;
}

static bool send_instruction(Vc256_masked_board_transport& dut,
                             std::uint32_t instruction) {
    if (!send_request_byte(dut, kInstruction)) return false;
    for (unsigned index = 0; index < 4; ++index) {
        if (!send_request_byte(
                dut, static_cast<std::uint8_t>(instruction >> (index * 8)))) {
            return false;
        }
    }
    dut.eval();
    if (dut.verify_transport_state_o != 2) return false;
    tick(dut);
    dut.eval();
    return dut.verify_transport_state_o == 0 &&
           dut.verify_instruction_buffer_o == 0;
}

static bool start_provision(Vc256_masked_board_transport& dut,
                            unsigned address) {
    if (!send_request_byte(dut, kProvisionStart) ||
        !send_request_byte(dut, static_cast<std::uint8_t>(address))) {
        return false;
    }
    dut.eval();
    if (dut.verify_transport_state_o != 4) return false;
    tick(dut);
    dut.eval();
    return dut.verify_transport_state_o == 0 &&
           dut.verify_provision_active_o &&
           dut.verify_provision_addr_o == address;
}

static bool send_provision_bytes(Vc256_masked_board_transport& dut,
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
    tick(dut);
    dut.eval();
    return !dut.verify_provision_active_o &&
           !dut.verify_provision_word_valid_o &&
           is_zero(get_word(dut.verify_provision_share0_buffer_o)) &&
           is_zero(get_word(dut.verify_provision_share1_buffer_o));
}

static bool provision(Vc256_masked_board_transport& dut, unsigned address,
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

static bool send_random_word(Vc256_masked_board_transport& dut,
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

static bool read_response(Vc256_masked_board_transport& dut,
                          std::uint8_t command, unsigned length,
                          std::uint32_t& value, bool test_backpressure = false) {
    if (!send_request_byte(dut, command)) return false;
    dut.eval();
    if (!dut.response_valid_o) return false;

    if (test_backpressure) {
        const auto held_byte = dut.response_byte_o;
        const auto held_buffer = dut.verify_response_buffer_o;
        tick(dut);
        dut.eval();
        if (!dut.response_valid_o || dut.response_byte_o != held_byte ||
            dut.verify_response_buffer_o != held_buffer ||
            dut.verify_response_index_o != 0) {
            return false;
        }
    }

    value = 0;
    dut.response_ready_i = 1;
    for (unsigned index = 0; index < length; ++index) {
        dut.eval();
        if (!dut.response_valid_o) return false;
        value |= static_cast<std::uint32_t>(dut.response_byte_o) << (index * 8);
        tick(dut);
    }
    dut.response_ready_i = 0;
    dut.eval();
    return !dut.response_valid_o && dut.verify_transport_state_o == 0 &&
           dut.verify_response_buffer_o == 0;
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_masked_board_transport dut;
    reset(dut);

    // A physical reset is the out-of-band recovery path for an incomplete
    // public frame and must erase every transport buffer.
    if (!send_request_byte(dut, kInstruction) ||
        !send_request_byte(dut, 0xaa) || !send_request_byte(dut, 0xbb)) {
        return 1;
    }
    if (dut.verify_transport_state_o != 1 ||
        dut.verify_payload_count_o != 2 ||
        dut.verify_instruction_buffer_o != 0x0000bbaa) {
        return 2;
    }
    reset(dut);
    if (dut.verify_transport_state_o != 0 ||
        dut.verify_payload_count_o != 0 ||
        dut.verify_instruction_buffer_o != 0 ||
        dut.verify_response_buffer_o != 0 ||
        dut.verify_transport_fault_o) {
        return 3;
    }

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

    // Abort is a public command, while share bytes remain on their two
    // physically distinct lanes.
    if (!start_provision(dut, 3)) return 4;
    dut.provision_byte_valid_i = 1;
    for (unsigned index = 0; index < 7; ++index) {
        dut.provision_share0_byte_i = get_byte(a0, index);
        dut.provision_share1_byte_i = get_byte(a1, index);
        dut.eval();
        if (!dut.provision_byte_ready_o) return 5;
        tick(dut);
    }
    dut.provision_byte_valid_i = 0;
    if (!send_request_byte(dut, kProvisionAbort)) return 6;
    if (dut.verify_provision_active_o ||
        dut.verify_provision_byte_count_o != 0 ||
        !is_zero(get_word(dut.verify_provision_share0_buffer_o)) ||
        !is_zero(get_word(dut.verify_provision_share1_buffer_o))) {
        return 7;
    }

    if (!provision(dut, 1, a0, a1) || !provision(dut, 2, b0, b1)) return 8;
    if (!send_instruction(dut, encode(0x01, 3, 1, 2))) return 9;
    dut.verify_register_addr_i = 3;
    dut.eval();
    if (get_word(dut.verify_share0_data_o) != bit_xor(a0, b0) ||
        get_word(dut.verify_share1_data_o) != bit_xor(a1, b1)) {
        return 10;
    }
    if (dut.verify_shell_pc_o != 4 ||
        dut.verify_shell_instruction_count_o != 1) {
        std::cerr << "unexpected core counters after XOR: pc="
                  << dut.verify_shell_pc_o << " count="
                  << dut.verify_shell_instruction_count_o << "\n";
        return 10;
    }

    std::uint32_t response = 0;
    if (!read_response(dut, kReadStatus, 1, response, true) ||
        (response & 0x01) == 0 || (response & 0x2e) != 0) {
        return 11;
    }
    if (!read_response(dut, kReadStatus, 1, response) ||
        (response & 0x01) != 0) {
        return 12;
    }
    if (dut.verify_shell_pc_o != 4) {
        std::cerr << "PC changed during status reads: "
                  << dut.verify_shell_pc_o << "\n";
        return 12;
    }
    if (!read_response(dut, kReadPc, 4, response)) {
        std::cerr << "PC response framing failed\n";
        return 13;
    }
    if (response != 4) {
        std::cerr << "unexpected PC response: " << response << "\n";
        return 13;
    }
    if (!read_response(dut, kReadInstructionCount, 4, response) ||
        response != 1) {
        return 14;
    }

    const Word fresh_random = {0x31415926, 0x53589793, 0x23846264, 0x33832795,
                               0x02884197, 0x16939937, 0x51058209, 0x74944592};
    if (!send_random_word(dut, fresh_random) ||
        !send_instruction(dut, encode(0x02, 4, 1, 2))) {
        return 15;
    }
    tick(dut);
    const Word expected_and0 = bit_xor(bit_and(a0, b0), fresh_random);
    const Word expected_and1 =
        bit_xor(bit_xor(fresh_random, bit_and(a0, b1)),
                bit_xor(bit_and(a1, b0), bit_and(a1, b1)));
    dut.verify_register_addr_i = 4;
    dut.eval();
    if (get_word(dut.verify_share0_data_o) != expected_and0 ||
        get_word(dut.verify_share1_data_o) != expected_and1 ||
        dut.verify_random_word_valid_o ||
        !is_zero(get_word(dut.verify_random_buffer_o))) {
        return 16;
    }

    // Command-level wipe clears partial secret-bearing frames and starts the
    // fixed core scrub. Public status remains readable while the core is
    // terminal.
    if (!start_provision(dut, 5)) return 17;
    for (unsigned index = 0; index < 3; ++index) {
        dut.provision_byte_valid_i = 1;
        dut.provision_share0_byte_i = get_byte(a0, index);
        dut.provision_share1_byte_i = get_byte(a1, index);
        dut.random_byte_valid_i = 1;
        dut.random_byte_i = get_byte(fresh_random, index);
        dut.eval();
        if (!dut.provision_byte_ready_o || !dut.random_byte_ready_o) return 18;
        tick(dut);
    }
    dut.provision_byte_valid_i = 0;
    dut.random_byte_valid_i = 0;
    if (!send_request_byte(dut, kSecureWipe)) return 19;
    if (!dut.verify_shell_wipe_busy_o || dut.verify_provision_active_o ||
        dut.verify_provision_byte_count_o != 0 ||
        dut.verify_random_byte_count_o != 0 ||
        !is_zero(get_word(dut.verify_provision_share0_buffer_o)) ||
        !is_zero(get_word(dut.verify_provision_share1_buffer_o)) ||
        !is_zero(get_word(dut.verify_random_buffer_o))) {
        return 20;
    }
    unsigned wipe_cycles = 1;
    while (dut.verify_shell_wipe_busy_o) {
        tick(dut);
        if (++wipe_cycles > 32) return 21;
    }
    if (wipe_cycles != 32 || !dut.verify_shell_wipe_done_o) return 22;
    if (!read_response(dut, kReadStatus, 1, response) ||
        (response & 0x12) != 0x12) {
        return 23;
    }

    // Unknown commands and noncanonical provisioning addresses are transport
    // faults. Both immediately request a core wipe and lock out non-read
    // commands until physical reset.
    reset(dut);
    if (!send_request_byte(dut, 0xff) || !dut.verify_transport_fault_o ||
        !dut.verify_shell_wipe_busy_o) {
        return 24;
    }
    dut.request_byte_i = kInstruction;
    dut.request_valid_i = 1;
    dut.eval();
    if (dut.request_ready_o) return 25;
    dut.request_byte_i = kReadStatus;
    dut.eval();
    if (!dut.request_ready_o) return 26;
    dut.request_valid_i = 0;
    if (!read_response(dut, kReadStatus, 1, response) ||
        (response & 0x20) == 0) {
        return 27;
    }

    reset(dut);
    if (!send_request_byte(dut, kProvisionStart) ||
        !send_request_byte(dut, 0xe0) || !dut.verify_transport_fault_o ||
        !dut.verify_shell_wipe_busy_o) {
        return 28;
    }

    dut.final();
    std::cout
        << "masked board transport: public framing, distinct share/entropy "
           "lanes, status, faults, and wipe passed\n";
    return 0;
}
