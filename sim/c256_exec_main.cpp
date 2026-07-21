#include "Vc256_exec.h"
#include "verilated.h"

#include <array>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>

static bool parse_word(const std::string& text, VlWide<8>& out) {
    if (text.size() > 64 || text.empty()) return false;
    std::string padded(64 - text.size(), '0');
    padded += text;
    for (int index = 0; index < 8; ++index) {
        const auto start = 64 - (index + 1) * 8;
        std::istringstream chunk(padded.substr(start, 8));
        std::uint32_t value = 0;
        chunk >> std::hex >> value;
        if (!chunk || !chunk.eof()) return false;
        out[index] = value;
    }
    return true;
}

static void print_word(const VlWide<8>& word) {
    for (int index = 7; index >= 0; --index) {
        std::cout << std::hex << std::setfill('0') << std::setw(8) << word[index];
    }
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_exec dut;
    std::string lhs_text;
    std::string rhs_text;
    unsigned opcode = 0;
    unsigned immediate = 0;
    unsigned carry = 0;
    unsigned borrow = 0;

    while (std::cin >> std::hex >> opcode >> lhs_text >> rhs_text >> immediate >> carry >> borrow) {
        if (!parse_word(lhs_text, dut.lhs_i) || !parse_word(rhs_text, dut.rhs_i)) {
            std::cerr << "invalid 256-bit input word\n";
            return 2;
        }
        dut.opcode_i = opcode;
        dut.imm_i = immediate;
        dut.carry_i = carry;
        dut.borrow_i = borrow;
        dut.eval();
        print_word(dut.result_o);
        std::cout << ' ' << std::dec
                  << static_cast<unsigned>(dut.carry_o) << ' '
                  << static_cast<unsigned>(dut.borrow_o) << ' '
                  << static_cast<unsigned>(dut.zero_o) << ' '
                  << static_cast<unsigned>(dut.legal_o) << ' '
                  << static_cast<unsigned>(dut.write_o) << ' '
                  << static_cast<unsigned>(dut.halt_o) << '\n';
    }
    dut.final();
    return 0;
}
