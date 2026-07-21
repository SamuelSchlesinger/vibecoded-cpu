use c256::{Instruction, Machine, assemble};
use std::env;
use std::fs;
use std::process::ExitCode;

fn run() -> Result<(), String> {
    let mut arguments = env::args().skip(1);
    let command = arguments
        .next()
        .ok_or("usage: c256 <asm|disasm|run> <source-file>")?;
    let path = arguments.next().ok_or("missing source file")?;
    if arguments.next().is_some() {
        return Err("too many arguments".into());
    }
    let source = fs::read_to_string(&path).map_err(|error| format!("{path}: {error}"))?;
    match command.as_str() {
        "asm" => {
            for instruction in assemble(&source)? {
                println!("{:08x}", instruction.encode()?);
            }
        }
        "disasm" => {
            for (index, line) in source.lines().enumerate() {
                let digits = line.split('#').next().unwrap_or("").trim();
                if digits.is_empty() {
                    continue;
                }
                let digits = digits.strip_prefix("0x").unwrap_or(digits);
                let word = u32::from_str_radix(digits, 16)
                    .map_err(|_| format!("line {}: invalid 32-bit instruction word", index + 1))?;
                let instruction = Instruction::decode(word)
                    .map_err(|error| format!("line {}: {error}", index + 1))?;
                println!("{instruction}");
            }
        }
        "run" => {
            let mut machine = Machine::default();
            for instruction in assemble(&source)? {
                let pc = machine.pc;
                let result = machine.step(instruction)?;
                println!(
                    "pc={pc:08x} insn={:08x} value={:064x} c={} b={} z={}{}",
                    instruction.encode()?,
                    result.value,
                    result.flags.carry as u8,
                    result.flags.borrow as u8,
                    result.flags.zero as u8,
                    if result.halt { " halt" } else { "" },
                );
            }
            if !machine.halted {
                return Err("program ended without HALT".into());
            }
        }
        _ => return Err(format!("unknown command: {command}")),
    }
    Ok(())
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("c256: {error}");
            ExitCode::FAILURE
        }
    }
}
