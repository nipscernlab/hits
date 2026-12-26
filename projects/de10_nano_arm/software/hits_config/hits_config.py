"""Configures HITS on the board with the ARM, from the PC: it runs devmem on the board
through ssh.

    python hits_config.py IP action [value] [--dry-run]

    occupancy N   hit probability N/65536 in each filled crossing, 0 to 65535
    pedestal N    pedestal in ADC counts, -4096 to 4095
    stop          holds the simulator in reset (RUN = 0)
    restart       restarts the simulator from the beginning (RUN = 0, then RUN = 1)
    raw W         puts the 32-bit word W in the PIO as it is

The value is decimal or hexadecimal (0x...). --dry-run only shows the command.
"""
import subprocess
import sys

from hits_word import ADDRESS, devmem, write_commands


def lines(action, value=None):
    """The devmem lines of one action."""
    if action == "occupancy":
        if value is None or not 0 <= value <= 65535:
            raise ValueError(f"occupancy {value} out of 0 to 65535")
        return write_commands(ADDRESS["OCCUPANCY"], value)
    if action == "pedestal":
        if value is None or not -4096 <= value <= 4095:
            raise ValueError(f"pedestal {value} out of -4096 to 4095")
        return write_commands(ADDRESS["PEDESTAL"], value)
    if action == "stop":
        return write_commands(ADDRESS["CONTROL"], 0)
    if action == "restart":
        return write_commands(ADDRESS["CONTROL"], 0) + write_commands(ADDRESS["CONTROL"], 1)
    if action == "raw":
        if value is None or not 0 <= value <= 0xFFFFFFFF:
            raise ValueError(f"raw {value} out of 0 to 0xFFFFFFFF")
        return [devmem(value)]
    raise ValueError(f"unknown action: {action}")


def ssh_command(ip, commands):
    """The list subprocess.run takes to run the lines on the board."""
    return ["ssh", "root@" + ip, " && ".join(commands)]


def main(argv):
    args = list(argv)
    dry_run = "--dry-run" in args
    if dry_run:
        args.remove("--dry-run")
    if len(args) not in (2, 3):
        print(__doc__)
        return 1
    try:
        value = int(args[2], 0) if len(args) == 3 else None
        cmd = ssh_command(args[0], lines(args[1], value))
    except ValueError as e:
        print("error:", e)
        return 1
    print(f'{cmd[0]} {cmd[1]} "{cmd[2]}"')
    if dry_run:
        return 0
    return subprocess.run(cmd).returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
