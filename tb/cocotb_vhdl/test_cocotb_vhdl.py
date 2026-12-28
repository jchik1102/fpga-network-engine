"""Runs the FIFO's cocotb tests on the VHDL version with GHDL."""
import os
import sys
from pathlib import Path

from cocotb_tools.runner import get_runner

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
TESTS = ROOT / "tb/cocotb"
sys.path.insert(0, str(TESTS))

MUTANTS = {
    "full_misses_lap": (
        "full <= '1' when w_gray = ((not r_sync2(ADDR downto ADDR-1)) & r_sync2(ADDR-2 downto 0)) else '0';",
        "full <= '0';"),
    "write_ignores_full": ("s_ready_i <= not s_rst and not full;", "s_ready_i <= not s_rst;"),
    "read_ignores_ready": ("if m_valid_i = '1' and m_ready = '1' then", "if m_valid_i = '1' then"),
    "empty_misses_data": ("empty <= '1' when r_gray = w_sync2 else '0';", "empty <= '0';"),
}


SIM = os.environ.get("COCOTB_SIM", "ghdl")


def test_cdc_fifo_vhdl():
    source = ROOT / "rtl/vhdl/stream_cdc_fifo.vhd"
    mutant = os.environ.get("CDC_MUTANT")
    build = HERE / "sim_build" / ((f"{SIM}_" if SIM != "ghdl" else "") + ("stream_cdc_fifo_" + mutant if mutant else "stream_cdc_fifo"))
    if mutant:
        old, new = MUTANTS[mutant]
        text = source.read_text()
        assert text.count(old) == 1, f"mutant {mutant} does not apply"
        build.mkdir(parents=True, exist_ok=True)
        source = build / "stream_cdc_fifo_mutant.vhd"
        source.write_text(text.replace(old, new))
    runner = get_runner(SIM)
    runner.build(sources=[source], hdl_toplevel="stream_cdc_fifo", build_dir=build,
                 build_args=["--std=08"] if SIM == "ghdl" else ["-2008"], always=True)
    runner.test(hdl_toplevel="stream_cdc_fifo", test_module="cdc_fifo_tests", test_dir=build,
                build_dir=build, test_args=["--std=08"] if SIM == "ghdl" else ["-t", "1ps"])
