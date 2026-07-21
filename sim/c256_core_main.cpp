#include "Vc256_core.h"
#include "verilated.h"

#include <cstdlib>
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

static unsigned drain_wipe(Vc256_core& dut) {
    unsigned cycles = 0;
    while (dut.wipe_busy_o) {
        tick(dut);
        if (++cycles > 32) {
            std::cerr << "wipe exceeded fixed latency\n";
            std::exit(3);
        }
    }
    return cycles;
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_core dut;
    dut.clk_i = 0;
    dut.rst_ni = 0;
    dut.secure_wipe_i = 0;
    dut.external_fault_i = 0;
    dut.data_response_valid_i = 0;
    for (unsigned index = 0; index < 8; ++index) {
        dut.data_response_data_i[index] = 0;
    }
    dut.data_response_error_i = 0;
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
    unsigned wipe_cycles = 0;
    while (std::getline(std::cin, line)) {
        if (line.empty()) continue;
        std::istringstream input(line);
        if (line == "w") {
            dut.secure_wipe_i = 1;
            tick(dut);
            wipe_cycles = 1;
            dut.secure_wipe_i = 0;
            dut.eval();
            wipe_cycles += drain_wipe(dut);
        } else if (line == "d") {
            wipe_cycles = drain_wipe(dut);
        } else if (line.rfind("f ", 0) == 0) {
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

    bool checks_zero = true;
    for (unsigned index = 0; index < 32; ++index) {
        dut.verify_register_addr_i = index;
        dut.eval();
        checks_zero = checks_zero && dut.verify_register_check_o == 0;
    }

    std::cout << std::hex << std::setfill('0')
              << "pc=" << std::setw(8) << dut.pc_o
              << " count=" << std::setw(8) << dut.instruction_count_o
              << std::dec
              << " halted=" << static_cast<unsigned>(dut.halted_o)
              << " fault=" << static_cast<unsigned>(dut.fault_o)
              << " wipe_busy=" << static_cast<unsigned>(dut.wipe_busy_o)
              << " wipe_done=" << static_cast<unsigned>(dut.wipe_done_o)
              << " wipe_cycles=" << wipe_cycles
              << " checks_zero=" << static_cast<unsigned>(checks_zero)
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
