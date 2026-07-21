#include "Vc256_masked_and.h"
#include "verilated.h"

#include <array>
#include <cstdint>
#include <iostream>

static void tick(Vc256_masked_and& dut) {
    dut.clk_i = 0;
    dut.eval();
    dut.clk_i = 1;
    dut.eval();
}

static std::uint64_t random_state = 0x9e3779b97f4a7c15ULL;

static std::uint32_t next_random() {
    random_state ^= random_state >> 12;
    random_state ^= random_state << 25;
    random_state ^= random_state >> 27;
    return static_cast<std::uint32_t>(random_state * 0x2545f4914f6cdd1dULL);
}

static void fill_inputs(Vc256_masked_and& dut) {
    for (int index = 0; index < 8; ++index) {
        dut.a_share0_i[index] = next_random();
        dut.a_share1_i[index] = next_random();
        dut.b_share0_i[index] = next_random();
        dut.b_share1_i[index] = next_random();
        dut.random_i[index] = next_random();
    }
}

static bool result_is_exact(const Vc256_masked_and& dut) {
    for (int index = 0; index < 8; ++index) {
        const std::uint32_t p00 = dut.a_share0_i[index] & dut.b_share0_i[index];
        const std::uint32_t p01 = dut.a_share0_i[index] & dut.b_share1_i[index];
        const std::uint32_t p10 = dut.a_share1_i[index] & dut.b_share0_i[index];
        const std::uint32_t p11 = dut.a_share1_i[index] & dut.b_share1_i[index];
        const std::uint32_t expected0 = p00 ^ dut.random_i[index];
        const std::uint32_t expected1 =
            dut.random_i[index] ^ p01 ^ p10 ^ p11;
        if (dut.result_share0_o[index] != expected0 ||
            dut.result_share1_o[index] != expected1) {
            return false;
        }
        const std::uint32_t recombined =
            dut.result_share0_o[index] ^ dut.result_share1_o[index];
        const std::uint32_t expected =
            (dut.a_share0_i[index] ^ dut.a_share1_i[index]) &
            (dut.b_share0_i[index] ^ dut.b_share1_i[index]);
        if (recombined != expected) return false;
    }
    return true;
}

static std::array<std::uint32_t, 16> capture_result(
    const Vc256_masked_and& dut) {
    std::array<std::uint32_t, 16> result{};
    for (int index = 0; index < 8; ++index) {
        result[index] = dut.result_share0_o[index];
        result[index + 8] = dut.result_share1_o[index];
    }
    return result;
}

static bool result_is_zero(const Vc256_masked_and& dut) {
    for (int index = 0; index < 8; ++index) {
        if (dut.result_share0_o[index] != 0 || dut.result_share1_o[index] != 0) {
            return false;
        }
    }
    return true;
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vc256_masked_and dut;
    dut.clk_i = 0;
    dut.rst_ni = 0;
    dut.wipe_i = 0;
    dut.request_valid_i = 0;
    dut.random_valid_i = 0;
    fill_inputs(dut);
    tick(dut);
    tick(dut);
    dut.rst_ni = 1;
    dut.eval();

    dut.request_valid_i = 1;
    dut.random_valid_i = 0;
    dut.eval();
    if (dut.request_ready_o || !dut.random_ready_o) return 1;
    tick(dut);
    if (dut.response_valid_o) return 2;

    dut.random_valid_i = 1;
    dut.eval();
    if (!dut.request_ready_o || !dut.random_ready_o) return 3;
    tick(dut);
    if (!dut.response_valid_o || !result_is_exact(dut)) return 4;

    const auto held_result = capture_result(dut);
    dut.request_valid_i = 0;
    dut.random_valid_i = 0;
    fill_inputs(dut);
    tick(dut);
    if (dut.response_valid_o || capture_result(dut) != held_result) return 5;

    dut.request_valid_i = 1;
    dut.random_valid_i = 1;
    for (int vector = 0; vector < 4096; ++vector) {
        fill_inputs(dut);
        dut.eval();
        if (!dut.request_ready_o || !dut.random_ready_o) return 6;
        tick(dut);
        if (!dut.response_valid_o || !result_is_exact(dut)) return 7;
    }

    dut.wipe_i = 1;
    dut.eval();
    if (dut.request_ready_o || dut.random_ready_o) return 8;
    tick(dut);
    if (dut.response_valid_o || !result_is_zero(dut)) return 9;

    dut.final();
    std::cout << "masked AND: 4096 fixed-latency vectors and entropy/wipe handshake passed\n";
    return 0;
}
