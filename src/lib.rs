use std::fmt;
use std::str::FromStr;

#[derive(Clone, Copy, Default, Eq, PartialEq)]
pub struct Word(pub [u64; 4]);

impl Word {
    pub const ZERO: Self = Self([0; 4]);

    pub const fn from_u64(value: u64) -> Self {
        Self([value, 0, 0, 0])
    }

    pub fn is_zero(self) -> bool {
        self.0 == [0; 4]
    }

    pub fn overflowing_add(self, rhs: Self, carry_in: bool) -> (Self, bool) {
        let mut out = [0; 4];
        let mut carry = carry_in as u128;
        for (index, slot) in out.iter_mut().enumerate() {
            let sum = self.0[index] as u128 + rhs.0[index] as u128 + carry;
            *slot = sum as u64;
            carry = sum >> 64;
        }
        (Self(out), carry != 0)
    }

    pub fn overflowing_sub(self, rhs: Self, borrow_in: bool) -> (Self, bool) {
        let mut out = [0; 4];
        let mut borrow = borrow_in as u128;
        for (index, slot) in out.iter_mut().enumerate() {
            let lhs = self.0[index] as u128;
            let subtrahend = rhs.0[index] as u128 + borrow;
            if lhs >= subtrahend {
                *slot = (lhs - subtrahend) as u64;
                borrow = 0;
            } else {
                *slot = ((1u128 << 64) + lhs - subtrahend) as u64;
                borrow = 1;
            }
        }
        (Self(out), borrow != 0)
    }

    pub fn rotate_right(self, amount: u8) -> Self {
        let amount = amount as usize;
        if amount == 0 {
            return self;
        }
        let limb_shift = amount / 64;
        let bit_shift = amount % 64;
        let mut out = [0; 4];
        for (index, slot) in out.iter_mut().enumerate() {
            let low = self.0[(index + limb_shift) % 4];
            if bit_shift == 0 {
                *slot = low;
            } else {
                let high = self.0[(index + limb_shift + 1) % 4];
                *slot = (low >> bit_shift) | (high << (64 - bit_shift));
            }
        }
        Self(out)
    }

    pub fn rotate_left(self, amount: u8) -> Self {
        self.rotate_right(0u8.wrapping_sub(amount))
    }
}

impl std::ops::BitXor for Word {
    type Output = Self;

    fn bitxor(self, rhs: Self) -> Self::Output {
        Self(std::array::from_fn(|i| self.0[i] ^ rhs.0[i]))
    }
}

impl std::ops::BitAnd for Word {
    type Output = Self;

    fn bitand(self, rhs: Self) -> Self::Output {
        Self(std::array::from_fn(|i| self.0[i] & rhs.0[i]))
    }
}

impl std::ops::BitOr for Word {
    type Output = Self;

    fn bitor(self, rhs: Self) -> Self::Output {
        Self(std::array::from_fn(|i| self.0[i] | rhs.0[i]))
    }
}

impl std::ops::Not for Word {
    type Output = Self;

    fn not(self) -> Self::Output {
        Self(std::array::from_fn(|i| !self.0[i]))
    }
}

impl fmt::LowerHex for Word {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        for limb in self.0.iter().rev() {
            write!(f, "{limb:016x}")?;
        }
        Ok(())
    }
}

impl fmt::Debug for Word {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "0x{self:x}")
    }
}

impl FromStr for Word {
    type Err = String;

    fn from_str(text: &str) -> Result<Self, Self::Err> {
        let digits = text.trim().strip_prefix("0x").unwrap_or(text.trim());
        if digits.is_empty() || digits.len() > 64 || !digits.bytes().all(|b| b.is_ascii_hexdigit())
        {
            return Err(format!("invalid 256-bit hexadecimal word: {text}"));
        }
        let mut limbs = [0; 4];
        for (index, chunk_end) in (1..=digits.len()).rev().step_by(16).enumerate() {
            let chunk_start = chunk_end.saturating_sub(16);
            limbs[index] = u64::from_str_radix(&digits[chunk_start..chunk_end], 16)
                .map_err(|error| error.to_string())?;
        }
        Ok(Self(limbs))
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
#[repr(u8)]
pub enum Opcode {
    Nop = 0x00,
    Wxor = 0x01,
    Wand = 0x02,
    Wor = 0x03,
    Wnot = 0x04,
    Wli = 0x05,
    Wadd = 0x08,
    Waddc = 0x09,
    Wsub = 0x0a,
    Wsubb = 0x0b,
    Wrol = 0x10,
    Wror = 0x11,
    Wld = 0x12,
    Wst = 0x13,
    Halt = 0x3f,
}

impl TryFrom<u8> for Opcode {
    type Error = String;

    fn try_from(value: u8) -> Result<Self, Self::Error> {
        match value {
            0x00 => Ok(Self::Nop),
            0x01 => Ok(Self::Wxor),
            0x02 => Ok(Self::Wand),
            0x03 => Ok(Self::Wor),
            0x04 => Ok(Self::Wnot),
            0x05 => Ok(Self::Wli),
            0x08 => Ok(Self::Wadd),
            0x09 => Ok(Self::Waddc),
            0x0a => Ok(Self::Wsub),
            0x0b => Ok(Self::Wsubb),
            0x10 => Ok(Self::Wrol),
            0x11 => Ok(Self::Wror),
            0x12 => Ok(Self::Wld),
            0x13 => Ok(Self::Wst),
            0x3f => Ok(Self::Halt),
            _ => Err(format!("illegal opcode 0x{value:02x}")),
        }
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Instruction {
    pub opcode: Opcode,
    pub rd: u8,
    pub rs1: u8,
    pub rs2: u8,
    pub imm: u8,
}

impl Instruction {
    pub fn encode(self) -> Result<u32, String> {
        self.validate()?;
        Ok(((self.opcode as u32) << 26)
            | ((self.rd as u32) << 21)
            | ((self.rs1 as u32) << 16)
            | ((self.rs2 as u32) << 11)
            | self.imm as u32)
    }

    pub fn decode(word: u32) -> Result<Self, String> {
        if ((word >> 8) & 0x7) != 0 {
            return Err("reserved instruction bits 10:8 must be zero".into());
        }
        let instruction = Self {
            opcode: Opcode::try_from((word >> 26) as u8)?,
            rd: ((word >> 21) & 0x1f) as u8,
            rs1: ((word >> 16) & 0x1f) as u8,
            rs2: ((word >> 11) & 0x1f) as u8,
            imm: word as u8,
        };
        instruction.validate()?;
        Ok(instruction)
    }

    pub fn validate(self) -> Result<(), String> {
        if self.rd >= 32 || self.rs1 >= 32 || self.rs2 >= 32 {
            return Err("wide register index exceeds 31".into());
        }
        let invalid = match self.opcode {
            Opcode::Nop | Opcode::Halt => {
                self.rd != 0 || self.rs1 != 0 || self.rs2 != 0 || self.imm != 0
            }
            Opcode::Wnot => self.rs2 != 0 || self.imm != 0,
            Opcode::Wli => self.rs1 != 0 || self.rs2 != 0,
            Opcode::Wld => self.rs1 != 0 || self.rs2 != 0,
            Opcode::Wst => self.rd != 0 || self.rs2 != 0,
            Opcode::Wrol | Opcode::Wror => self.rs2 != 0,
            _ => self.imm != 0,
        };
        if invalid {
            Err(format!("noncanonical operands for {:?}", self.opcode))
        } else {
            Ok(())
        }
    }
}

impl fmt::Display for Instruction {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self.opcode {
            Opcode::Nop => write!(f, "nop"),
            Opcode::Halt => write!(f, "halt"),
            Opcode::Wnot => write!(f, "wnot w{}, w{}", self.rd, self.rs1),
            Opcode::Wli => write!(f, "wli w{}, 0x{:02x}", self.rd, self.imm),
            Opcode::Wrol => write!(f, "wrol w{}, w{}, {}", self.rd, self.rs1, self.imm),
            Opcode::Wror => write!(f, "wror w{}, w{}, {}", self.rd, self.rs1, self.imm),
            Opcode::Wld => write!(f, "wld w{}, 0x{:02x}", self.rd, self.imm),
            Opcode::Wst => write!(f, "wst w{}, 0x{:02x}", self.rs1, self.imm),
            opcode => {
                let mnemonic = match opcode {
                    Opcode::Wxor => "wxor",
                    Opcode::Wand => "wand",
                    Opcode::Wor => "wor",
                    Opcode::Wadd => "wadd",
                    Opcode::Waddc => "waddc",
                    Opcode::Wsub => "wsub",
                    Opcode::Wsubb => "wsubb",
                    _ => unreachable!("all remaining opcodes are three-register operations"),
                };
                write!(f, "{mnemonic} w{}, w{}, w{}", self.rd, self.rs1, self.rs2)
            }
        }
    }
}

#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct Flags {
    pub carry: bool,
    pub borrow: bool,
    pub zero: bool,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct ExecResult {
    pub value: Word,
    pub flags: Flags,
    pub write_rd: bool,
    pub halt: bool,
}

pub fn execute(instruction: Instruction, lhs: Word, rhs: Word, flags: Flags) -> ExecResult {
    let (value, carry, borrow, write_rd, halt) = match instruction.opcode {
        Opcode::Nop => (Word::ZERO, false, false, false, false),
        Opcode::Halt => (Word::ZERO, false, false, false, true),
        Opcode::Wxor => (lhs ^ rhs, false, false, true, false),
        Opcode::Wand => (lhs & rhs, false, false, true, false),
        Opcode::Wor => (lhs | rhs, false, false, true, false),
        Opcode::Wnot => (!lhs, false, false, true, false),
        Opcode::Wli => (
            Word::from_u64(instruction.imm as u64),
            false,
            false,
            true,
            false,
        ),
        Opcode::Wadd => {
            let (value, carry) = lhs.overflowing_add(rhs, false);
            (value, carry, false, true, false)
        }
        Opcode::Waddc => {
            let (value, carry) = lhs.overflowing_add(rhs, flags.carry);
            (value, carry, false, true, false)
        }
        Opcode::Wsub => {
            let (value, borrow) = lhs.overflowing_sub(rhs, false);
            (value, false, borrow, true, false)
        }
        Opcode::Wsubb => {
            let (value, borrow) = lhs.overflowing_sub(rhs, flags.borrow);
            (value, false, borrow, true, false)
        }
        Opcode::Wrol => (lhs.rotate_left(instruction.imm), false, false, true, false),
        Opcode::Wror => (lhs.rotate_right(instruction.imm), false, false, true, false),
        Opcode::Wld => (rhs, false, false, true, false),
        Opcode::Wst => (Word::ZERO, false, false, false, false),
    };
    ExecResult {
        value,
        flags: Flags {
            carry,
            borrow,
            zero: value.is_zero(),
        },
        write_rd,
        halt,
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Machine {
    pub registers: [Word; 32],
    pub memory: [Word; 256],
    pub memory_initialized: [bool; 256],
    pub flags: Flags,
    pub pc: u32,
    pub halted: bool,
}

impl Default for Machine {
    fn default() -> Self {
        Self {
            registers: [Word::ZERO; 32],
            memory: [Word::ZERO; 256],
            memory_initialized: [false; 256],
            flags: Flags::default(),
            pc: 0,
            halted: false,
        }
    }
}

impl Machine {
    pub fn step(&mut self, instruction: Instruction) -> Result<ExecResult, String> {
        if self.halted {
            return Err("machine is halted".into());
        }
        instruction.validate()?;
        if instruction.opcode == Opcode::Wld && !self.memory_initialized[instruction.imm as usize] {
            return Err(format!(
                "uninitialized data memory address {}",
                instruction.imm
            ));
        }
        let result = execute(
            instruction,
            self.registers[instruction.rs1 as usize],
            if instruction.opcode == Opcode::Wld {
                self.memory[instruction.imm as usize]
            } else {
                self.registers[instruction.rs2 as usize]
            },
            self.flags,
        );
        if instruction.opcode == Opcode::Wst {
            self.memory[instruction.imm as usize] = self.registers[instruction.rs1 as usize];
            self.memory_initialized[instruction.imm as usize] = true;
        }
        if result.write_rd {
            self.registers[instruction.rd as usize] = result.value;
            self.flags = result.flags;
        }
        self.pc = self.pc.checked_add(4).ok_or("program counter overflow")?;
        self.halted = result.halt;
        Ok(result)
    }
}

fn register(text: &str) -> Result<u8, String> {
    let number = text
        .strip_prefix('w')
        .ok_or_else(|| format!("expected wide register, got {text}"))?;
    let index = number
        .parse::<u8>()
        .map_err(|_| format!("invalid wide register: {text}"))?;
    if index < 32 {
        Ok(index)
    } else {
        Err(format!("wide register out of range: {text}"))
    }
}

fn immediate(text: &str) -> Result<u8, String> {
    if let Some(hex) = text.strip_prefix("0x") {
        u8::from_str_radix(hex, 16).map_err(|_| format!("invalid eight-bit immediate: {text}"))
    } else {
        text.parse::<u8>()
            .map_err(|_| format!("invalid eight-bit immediate: {text}"))
    }
}

pub fn assemble_line(line: &str) -> Result<Option<Instruction>, String> {
    let source = line
        .split('#')
        .next()
        .unwrap_or("")
        .trim()
        .to_ascii_lowercase();
    if source.is_empty() {
        return Ok(None);
    }
    let fields: Vec<_> = source
        .split(|character: char| character.is_ascii_whitespace() || character == ',')
        .filter(|field| !field.is_empty())
        .collect();
    let zero = || Instruction {
        opcode: Opcode::Nop,
        rd: 0,
        rs1: 0,
        rs2: 0,
        imm: 0,
    };
    let instruction = match fields.as_slice() {
        ["nop"] => zero(),
        ["halt"] => Instruction {
            opcode: Opcode::Halt,
            ..zero()
        },
        [mnemonic, rd, rs1, imm] if *mnemonic == "wrol" || *mnemonic == "wror" => Instruction {
            opcode: if *mnemonic == "wrol" {
                Opcode::Wrol
            } else {
                Opcode::Wror
            },
            rd: register(rd)?,
            rs1: register(rs1)?,
            rs2: 0,
            imm: immediate(imm)?,
        },
        [mnemonic, rd, rs1, rs2] => {
            let opcode = match *mnemonic {
                "wxor" => Opcode::Wxor,
                "wand" => Opcode::Wand,
                "wor" => Opcode::Wor,
                "wadd" => Opcode::Wadd,
                "waddc" => Opcode::Waddc,
                "wsub" => Opcode::Wsub,
                "wsubb" => Opcode::Wsubb,
                _ => return Err(format!("unknown three-register instruction: {mnemonic}")),
            };
            Instruction {
                opcode,
                rd: register(rd)?,
                rs1: register(rs1)?,
                rs2: register(rs2)?,
                imm: 0,
            }
        }
        ["wnot", rd, rs1] => Instruction {
            opcode: Opcode::Wnot,
            rd: register(rd)?,
            rs1: register(rs1)?,
            rs2: 0,
            imm: 0,
        },
        ["wli", rd, imm] => Instruction {
            opcode: Opcode::Wli,
            rd: register(rd)?,
            rs1: 0,
            rs2: 0,
            imm: immediate(imm)?,
        },
        ["wld", rd, imm] => Instruction {
            opcode: Opcode::Wld,
            rd: register(rd)?,
            rs1: 0,
            rs2: 0,
            imm: immediate(imm)?,
        },
        ["wst", rs1, imm] => Instruction {
            opcode: Opcode::Wst,
            rd: 0,
            rs1: register(rs1)?,
            rs2: 0,
            imm: immediate(imm)?,
        },
        _ => return Err(format!("invalid instruction syntax: {line}")),
    };
    instruction.validate()?;
    Ok(Some(instruction))
}

pub fn assemble(source: &str) -> Result<Vec<Instruction>, String> {
    source
        .lines()
        .enumerate()
        .filter_map(|(index, line)| match assemble_line(line) {
            Ok(Some(instruction)) => Some(Ok(instruction)),
            Ok(None) => None,
            Err(error) => Some(Err(format!("line {}: {error}", index + 1))),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn word_hex_round_trip() {
        let text = "0123456789abcdef00112233445566778899aabbccddeefffedcba9876543210";
        let word: Word = text.parse().unwrap();
        assert_eq!(format!("{word:x}"), text);
    }

    #[test]
    fn arithmetic_boundaries() {
        let max: Word = "ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff"
            .parse()
            .unwrap();
        let (sum, carry) = max.overflowing_add(Word::from_u64(1), false);
        assert_eq!(sum, Word::ZERO);
        assert!(carry);
        let (difference, borrow) = Word::ZERO.overflowing_sub(Word::from_u64(1), false);
        assert_eq!(difference, max);
        assert!(borrow);
    }

    #[test]
    fn rotations_are_inverses() {
        let word: Word = "0123456789abcdef00112233445566778899aabbccddeefffedcba9876543210"
            .parse()
            .unwrap();
        for amount in 0..=255u8 {
            assert_eq!(word.rotate_left(amount).rotate_right(amount), word);
        }
    }

    #[test]
    fn encoding_round_trip_and_rejects_aliases() {
        for opcode in [Opcode::Wxor, Opcode::Wadd, Opcode::Wsub] {
            let instruction = Instruction {
                opcode,
                rd: 31,
                rs1: 12,
                rs2: 7,
                imm: 0,
            };
            assert_eq!(
                Instruction::decode(instruction.encode().unwrap()).unwrap(),
                instruction
            );
        }
        let canonical = Instruction {
            opcode: Opcode::Nop,
            rd: 0,
            rs1: 0,
            rs2: 0,
            imm: 0,
        }
        .encode()
        .unwrap();
        assert!(Instruction::decode(canonical | 1).is_err());
        assert!(Instruction::decode(canonical | (1 << 8)).is_err());
    }

    #[test]
    fn assembly_disassembly_round_trip() {
        let source = [
            "nop",
            "wli w31, 0xff",
            "wxor w1, w2, w3",
            "wand w1, w2, w3",
            "wor w1, w2, w3",
            "wnot w1, w2",
            "wadd w1, w2, w3",
            "waddc w1, w2, w3",
            "wsub w1, w2, w3",
            "wsubb w1, w2, w3",
            "wrol w1, w2, 255",
            "wror w1, w2, 64",
            "wld w1, 7",
            "wst w2, 7",
            "halt",
        ];
        for text in source {
            let instruction = assemble_line(text).unwrap().unwrap();
            let rendered = instruction.to_string();
            assert_eq!(assemble_line(&rendered).unwrap().unwrap(), instruction);
        }
    }

    #[test]
    fn assembles_and_runs_program() {
        let program =
            assemble("wli w1, 17\nwli w2, 34\nwxor w3, w1, w2\nwadd w4, w1, w2\nhalt\n").unwrap();
        let mut machine = Machine::default();
        for instruction in program {
            machine.step(instruction).unwrap();
        }
        assert_eq!(machine.registers[3], Word::from_u64(51));
        assert_eq!(machine.registers[4], Word::from_u64(51));
        assert!(machine.halted);
    }

    #[test]
    fn data_memory_round_trip_and_uninitialized_rejection() {
        let program = assemble("wli w1, 0xa5\nwst w1, 7\nwli w1, 0\nwld w2, 7\nhalt\n").unwrap();
        let mut machine = Machine::default();
        for instruction in program {
            machine.step(instruction).unwrap();
        }
        assert_eq!(machine.memory[7], Word::from_u64(0xa5));
        assert!(machine.memory_initialized[7]);
        assert_eq!(machine.registers[2], Word::from_u64(0xa5));

        let mut empty = Machine::default();
        let load = assemble_line("wld w1, 8").unwrap().unwrap();
        assert!(empty.step(load).is_err());
        assert_eq!(empty.pc, 0);
    }
}
