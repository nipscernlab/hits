"""Test of hits_word.py and hits_config.py, with no board and no network.

    python test_hits_config.py
"""
import contextlib
import io
import subprocess
import unittest

import hits_config as hc
import hits_word as hw

D = "devmem 0xFF203000 32 0x"


class Words(unittest.TestCase):
    def test_words(self):
        for args, want in [((4, 146, 1), 0x00140092), ((4, 146, 0), 0x00040092),
                           ((3, 32768, 1), 0x00138000), ((2, 1, 1), 0x00120001),
                           ((0, 0, 0), 0), ((4, -4, 1), 0x0014FFFC),
                           ((11, 65535, 0), 0x000BFFFF)]:
            self.assertEqual(hw.word(*args), want, args)

    def test_refused(self):
        for args in [(16, 0, 0), (-1, 0, 0), (3, 65536, 0), (3, -32769, 0), (3, 0, 2)]:
            with self.assertRaises(ValueError, msg=args):
                hw.word(*args)


class Actions(unittest.TestCase):
    def test_lines(self):
        for args, want in [(("occupancy", 32768), ["00138000", "00038000"]),
                           (("occupancy", 0), ["00130000", "00030000"]),
                           (("pedestal", 146), ["00140092", "00040092"]),
                           (("pedestal", -4), ["0014fffc", "0004fffc"]),
                           (("stop",), ["00120000", "00020000"]),
                           (("restart",), ["00120000", "00020000", "00120001", "00020001"]),
                           (("raw", 0x7F), ["0000007f"]), (("raw", 0), ["00000000"])]:
            self.assertEqual(hc.lines(*args), [D + w for w in want], args)

    def test_refused(self):
        for args in [("occupancy", 65536), ("occupancy", -1), ("occupancy",),
                     ("pedestal", 4096), ("pedestal", -4097), ("raw", 1 << 32), ("start", 1)]:
            with self.assertRaises(ValueError, msg=args):
                hc.lines(*args)

    def test_ssh(self):
        self.assertEqual(hc.ssh_command("10.0.0.2", ["a", "b"]), ["ssh", "root@10.0.0.2", "a && b"])

    def test_main(self):
        """--dry-run runs nothing, a wrong command returns 1 and runs nothing."""
        ran = []
        original = subprocess.run
        subprocess.run = lambda *a, **k: ran.append(a)
        try:
            for argv, want in [(["10.0.0.2", "occupancy", "32768", "--dry-run"], 0),
                               (["10.0.0.2", "pedestal", "0x92", "--dry-run"], 0),
                               (["10.0.0.2", "occupancy", "70000"], 1),
                               (["10.0.0.2", "occupancy", "abc"], 1),
                               (["10.0.0.2"], 1)]:
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(hc.main(argv), want, argv)
        finally:
            subprocess.run = original
        self.assertEqual(ran, [])


if __name__ == "__main__":
    unittest.main()
