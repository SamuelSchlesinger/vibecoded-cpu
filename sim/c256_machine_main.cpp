#include "Vc256_machine.h"
#include "verilated.h"

#include <cstdint>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

static void tick(Vc256_machine& dut) {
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

struct ScheduledDataFault {
    unsigned address;
    unsigned bit;
    unsigned after_count;
    bool applied;
};

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);

    unsigned program_length = 0;
    bool have_length = false;
    std::vector<std::pair<unsigned, std::uint32_t>> writes;
    std::vector<std::pair<unsigned, unsigned>> corruptions;
    std::vector<ScheduledDataFault> data_corruptions;
    std::string line;
    while (std::getline(std::cin, line)) {
        if (line.empty()) continue;
        std::istringstream input(line);
        std::string command;
        input >> command;
        if (command == "length") {
            input >> program_length;
            have_length = input && input.eof() && program_length <= 511;
            if (!have_length) {
                std::cerr << "invalid program length\n";
                return 2;
            }
        } else if (command == "fault" || command == "dfault") {
            unsigned address = 0;
            unsigned bit = 0;
            input >> address >> bit;
            const unsigned bit_limit = command == "fault" ? 39 : 312;
            if (!input || address >= 256 || bit >= bit_limit) {
                std::cerr << "invalid memory fault\n";
                return 2;
            }
            if (command == "fault") {
                if (!input.eof()) {
                    std::cerr << "invalid program fault schedule\n";
                    return 2;
                }
                corruptions.emplace_back(address, bit);
            } else {
                unsigned after_count = 0;
                input >> after_count;
                if (!input || !input.eof()) {
                    std::cerr << "invalid data fault schedule\n";
                    return 2;
                }
                data_corruptions.push_back({address, bit, after_count, false});
            }
        } else {
            unsigned address = 0;
            std::uint32_t instruction = 0;
            std::istringstream address_input(command);
            address_input >> address;
            input >> std::hex >> instruction;
            if (!address_input || !address_input.eof() || !input || !input.eof() ||
                address >= 256) {
                std::cerr << "invalid program write\n";
                return 2;
            }
            writes.emplace_back(address, instruction);
        }
    }
    if (!have_length) {
        std::cerr << "missing program length\n";
        return 2;
    }

    Vc256_machine dut;
    dut.clk_i = 0;
    dut.rst_ni = 0;
    dut.program_write_i = 0;
    dut.program_write_addr_i = 0;
    dut.program_write_data_i = 0;
    dut.start_i = 0;
    dut.program_length_i = 0;
    dut.secure_wipe_i = 0;
    dut.verify_register_addr_i = 0;
    dut.verify_register_corrupt_valid_i = 0;
    dut.verify_register_corrupt_register_i = 0;
    dut.verify_register_corrupt_bit_i = 0;
    dut.verify_program_corrupt_valid_i = 0;
    dut.verify_program_corrupt_addr_i = 0;
    dut.verify_program_corrupt_bit_i = 0;
    dut.verify_data_addr_i = 7;
    dut.verify_data_corrupt_valid_i = 0;
    dut.verify_data_corrupt_addr_i = 0;
    dut.verify_data_corrupt_bit_i = 0;
    tick(dut);
    tick(dut);
    dut.rst_ni = 1;
    dut.eval();

    for (const auto& write : writes) {
        const unsigned address = write.first;
        const std::uint32_t instruction = write.second;
        if (!dut.program_write_ready_o) {
            std::cerr << "program loader not ready\n";
            return 3;
        }
        dut.program_write_addr_i = address;
        dut.program_write_data_i = instruction;
        dut.program_write_i = 1;
        tick(dut);
        dut.program_write_i = 0;
        dut.eval();
    }
    for (const auto& corruption : corruptions) {
        const unsigned address = corruption.first;
        const unsigned bit = corruption.second;
        dut.verify_program_corrupt_addr_i = address;
        dut.verify_program_corrupt_bit_i = bit;
        dut.verify_program_corrupt_valid_i = 1;
        tick(dut);
        dut.verify_program_corrupt_valid_i = 0;
        dut.eval();
    }
    if (!dut.start_ready_o) {
        std::cerr << "machine not ready to start\n";
        return 3;
    }
    dut.program_length_i = program_length;
    dut.start_i = 1;
    tick(dut);
    dut.start_i = 0;
    dut.eval();

    unsigned cycles = 0;
    while (!dut.halted_o && !dut.fault_o) {
        bool injected = false;
        for (auto& corruption : data_corruptions) {
            if (!corruption.applied && dut.instruction_count_o == corruption.after_count) {
                dut.verify_data_corrupt_addr_i = corruption.address;
                dut.verify_data_corrupt_bit_i = corruption.bit;
                dut.verify_data_corrupt_valid_i = 1;
                tick(dut);
                dut.verify_data_corrupt_valid_i = 0;
                dut.eval();
                corruption.applied = true;
                injected = true;
                if (++cycles > 2048) {
                    std::cerr << "machine execution timeout\n";
                    return 3;
                }
                break;
            }
        }
        if (injected) continue;
        tick(dut);
        if (++cycles > 2048) {
            std::cerr << "machine execution timeout\n";
            return 3;
        }
    }
    for (const auto& corruption : data_corruptions) {
        if (!corruption.applied) {
            std::cerr << "data fault schedule was not reached\n";
            return 3;
        }
    }
    unsigned wipe_cycles = 0;
    while (dut.wipe_busy_o) {
        tick(dut);
        if (++wipe_cycles > 256) {
            std::cerr << "machine wipe timeout\n";
            return 3;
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
              << " running=" << static_cast<unsigned>(dut.running_o)
              << " halted=" << static_cast<unsigned>(dut.halted_o)
              << " fault=" << static_cast<unsigned>(dut.fault_o)
              << " wipe_busy=" << static_cast<unsigned>(dut.wipe_busy_o)
              << " wipe_done=" << static_cast<unsigned>(dut.wipe_done_o)
              << " cycles=" << cycles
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
    dut.verify_data_addr_i = 7;
    dut.eval();
    std::cout << "d7=";
    print_word(dut.verify_data_data_o);
    std::cout << std::dec
              << " initialized=" << static_cast<unsigned>(dut.verify_data_initialized_o)
              << " check=" << std::hex << std::setw(14)
              << static_cast<std::uint64_t>(dut.verify_data_check_o) << '\n';
    dut.final();
    return 0;
}
