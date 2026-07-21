#include "Vc256_core.h"
#include "verilated.h"

#include <cstdint>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>

static void tick(Vc256_core& dut) {
    dut.clk_i = 0;
    dut.eval();
    dut.clk_i = 1;
    dut.eval();
}

static void print_word(const VlWide<8>& word) {
    for (int index = 7; index >= 0; --index) {
        std::cout << std::hex << std::setfill('0') << std::setw(8) << word[index];
    }
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_core dut;
    dut.clk_i = 0;
    dut.rst_ni = 0;
    dut.instruction_valid_i = 0;
    dut.instruction_i = 0;
    dut.verify_register_addr_i = 0;
    dut.verify_corrupt_valid_i = 0;
    dut.verify_corrupt_register_i = 0;
    dut.verify_corrupt_bit_i = 0;
    tick(dut);
    tick(dut);
    dut.rst_ni = 1;
    dut.eval();

    std::string line;
    while (std::getline(std::cin, line)) {
        if (line.empty()) continue;
        std::istringstream input(line);
        if (line.rfind("f ", 0) == 0) {
            char command = 0;
            unsigned register_index = 0;
            unsigned bit_index = 0;
            input >> command >> register_index >> bit_index;
            if (!input || command != 'f' || register_index >= 32 || bit_index >= 312) {
                std::cerr << "invalid fault-injection command\n";
                return 2;
            }
            dut.verify_corrupt_register_i = register_index;
            dut.verify_corrupt_bit_i = bit_index;
            dut.verify_corrupt_valid_i = 1;
            tick(dut);
            dut.verify_corrupt_valid_i = 0;
            dut.eval();
        } else {
            std::uint32_t instruction = 0;
            input >> std::hex >> instruction;
            if (!input || !input.eof()) {
                std::cerr << "invalid instruction word\n";
                return 2;
            }
            if (!dut.instruction_ready_o) break;
            dut.instruction_i = instruction;
            dut.instruction_valid_i = 1;
            tick(dut);
            dut.instruction_valid_i = 0;
            dut.eval();
        }
    }

    std::cout << std::hex << std::setfill('0')
              << "pc=" << std::setw(8) << dut.pc_o
              << " count=" << std::setw(8) << dut.instruction_count_o
              << std::dec
              << " halted=" << static_cast<unsigned>(dut.halted_o)
              << " fault=" << static_cast<unsigned>(dut.fault_o)
              << " carry=" << static_cast<unsigned>(dut.verify_carry_o)
              << " borrow=" << static_cast<unsigned>(dut.verify_borrow_o)
              << " zero=" << static_cast<unsigned>(dut.verify_zero_o) << '\n';
    for (unsigned index = 0; index < 32; ++index) {
        dut.verify_register_addr_i = index;
        dut.eval();
        std::cout << 'w' << index << '=';
        print_word(dut.verify_register_data_o);
        std::cout << '\n';
    }
    dut.final();
    return 0;
}
