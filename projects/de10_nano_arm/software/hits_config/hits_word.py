"""The words the ARM writes in the PIO of the board: one write of the configuration bus
of HITS each (hardware/hits_hps_bridge.v).

    word = strobe << 20 | address << 16 | value (16 bits, two's complement)

A write is two words, the first with strobe 1 and the second with strobe 0.
"""

PIO = 0xFF203000    # led_pio: the lightweight bridge (0xFF200000) + 0x3000

# the registers of the bus: docs/guide/configuring.md, Table 2
ADDRESS = {
    "ID": 0,
    "CAPS": 1,
    "STATUS": 2,        # the same address: STATUS is read, CONTROL is written
    "CONTROL": 2,
    "OCCUPANCY": 3,
    "PEDESTAL": 4,
    "MODE": 5,
    "ORBIT_LEN": 6,
    "PHASE0": 7,
    "SIGMA": 8,
    "MEM_SEL": 9,
    "MEM_ADDR": 10,
    "MEM_DATA": 11,
}


def word(addr, value, strobe):
    """The 32-bit word of one step of a write."""
    if not 0 <= addr <= 15:
        raise ValueError(f"address {addr} out of 0 to 15")
    if not -32768 <= value <= 65535:
        raise ValueError(f"value {value} out of -32768 to 65535")
    if strobe not in (0, 1):
        raise ValueError(f"strobe {strobe} is not 0 or 1")
    return (strobe << 20) | (addr << 16) | (value & 0xFFFF)


def devmem(w):
    """The devmem line that puts one word in the PIO."""
    return f"devmem 0x{PIO:08X} 32 0x{w:08x}"


def write_commands(addr, value):
    """The two devmem lines of one write."""
    return [devmem(word(addr, value, 1)), devmem(word(addr, value, 0))]
