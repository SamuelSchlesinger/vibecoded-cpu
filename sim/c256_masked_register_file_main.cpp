#include "Vc256_masked_register_file.h"
#include "verilated.h"

#include <array>
#include <cstdint>
#include <iostream>

using Word = std::array<std::uint32_t, 8>;

static void tick(Vc256_masked_register_file& dut) {
    dut.clk_i = 0;
    dut.eval();
    dut.clk_i = 1;
    dut.eval();
}

static Word make_word(unsigned address, unsigned share) {
    Word word{};
    for (unsigned index = 0; index < word.size(); ++index) {
        word[index] = 0x9e3779b9U * (address + 1U) ^
                      0x7f4a7c15U * (index + 1U) ^
                      (share ? 0xa5a5a5a5U : 0x5a5a5a5aU);
    }
    return word;
}

template <typename Wide>
static void set_word(Wide& destination, const Word& word) {
    for (unsigned index = 0; index < word.size(); ++index) {
        destination[index] = word[index];
    }
}

template <typename Wide>
static bool equals_word(const Wide& actual, const Word& expected) {
    for (unsigned index = 0; index < expected.size(); ++index) {
        if (actual[index] != expected[index]) return false;
    }
    return true;
}

template <typename Wide>
static bool is_zero(const Wide& actual) {
    for (unsigned index = 0; index < 8; ++index) {
        if (actual[index] != 0) return false;
    }
    return true;
}

static void write_pair(Vc256_masked_register_file& dut, unsigned address) {
    dut.write_addr_i = address;
    set_word(dut.write_share0_i, make_word(address, 0));
    set_word(dut.write_share1_i, make_word(address, 1));
    dut.write_i = 1;
    tick(dut);
    dut.write_i = 0;
    dut.eval();
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_masked_register_file dut;
    dut.clk_i = 0;
    dut.rst_ni = 0;
    dut.lhs_addr_i = 0;
    dut.rhs_addr_i = 0;
    dut.write_i = 0;
    dut.write_addr_i = 0;
    set_word(dut.write_share0_i, Word{});
    set_word(dut.write_share1_i, Word{});
    dut.wipe_start_i = 0;
    dut.verify_register_addr_i = 0;
    dut.verify_corrupt_valid_i = 0;
    dut.verify_corrupt_share_i = 0;
    dut.verify_corrupt_register_i = 0;
    dut.verify_corrupt_bit_i = 0;
    tick(dut);
    tick(dut);
    dut.rst_ni = 1;
    dut.eval();

    for (unsigned address = 0; address < 32; ++address) {
        write_pair(dut, address);
    }
    for (unsigned address = 0; address < 32; ++address) {
        dut.lhs_addr_i = address;
        dut.rhs_addr_i = address;
        dut.verify_register_addr_i = address;
        dut.eval();
        if (dut.lhs_integrity_error_o || dut.rhs_integrity_error_o ||
            !equals_word(dut.lhs_share0_o, make_word(address, 0)) ||
            !equals_word(dut.lhs_share1_o, make_word(address, 1)) ||
            !equals_word(dut.verify_share0_data_o, make_word(address, 0)) ||
            !equals_word(dut.verify_share1_data_o, make_word(address, 1))) {
            return 1;
        }
    }

    constexpr unsigned fault_register = 7;
    dut.lhs_addr_i = fault_register;
    dut.rhs_addr_i = fault_register;
    for (unsigned share = 0; share < 2; ++share) {
        for (unsigned bit = 0; bit < 312; ++bit) {
            write_pair(dut, fault_register);
            dut.verify_corrupt_share_i = share;
            dut.verify_corrupt_register_i = fault_register;
            dut.verify_corrupt_bit_i = bit;
            dut.verify_corrupt_valid_i = 1;
            tick(dut);
            dut.verify_corrupt_valid_i = 0;
            dut.eval();
            if (!dut.lhs_integrity_error_o || !dut.rhs_integrity_error_o) {
                return 2;
            }
        }
    }
    write_pair(dut, fault_register);

    dut.wipe_start_i = 1;
    tick(dut);
    dut.wipe_start_i = 0;
    unsigned wipe_cycles = 1;
    while (dut.wipe_busy_o) {
        tick(dut);
        if (++wipe_cycles > 32) return 3;
    }
    if (wipe_cycles != 32 || !dut.wipe_done_o) return 4;

    for (unsigned address = 0; address < 32; ++address) {
        dut.verify_register_addr_i = address;
        dut.eval();
        if (!is_zero(dut.verify_share0_data_o) ||
            !is_zero(dut.verify_share1_data_o) ||
            dut.verify_share0_check_o != 0 || dut.verify_share1_check_o != 0) {
            return 5;
        }
    }

    dut.final();
    std::cout << "masked registers: 624 share faults and 32-cycle dual-bank wipe passed\n";
    return 0;
}
