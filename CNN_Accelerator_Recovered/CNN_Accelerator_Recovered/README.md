# INT8 CNN Convolution Accelerator (Recovered)

Recovered from the saved project report `CNN_Accelerator_Report_Exact_Template_Style.docx`. The source files preserve the SystemVerilog RTL and testbench as documented in that report.

## Design specification
- 4x4 input feature map
- 3x3 signed INT8 kernel
- stride 1, no padding
- 32-bit signed accumulation
- ReLU activation
- 2x2 output feature map
- One multiply-accumulate operation per clock

## Files
- `rtl/cnn_accelerator.sv` — accelerator RTL
- `tb/tb_cnn_accelerator.sv` — self-checking testbench

## Reported verification
The report records three passing test cases with Verilator 5.050. The all-ones kernel test produces `[54, 63, 90, 99]`; negative convolution results are clamped to zero by ReLU.

Note: This is a reconstruction from the report, not a recovered copy of the deleted original project directory. The report did not preserve the original waveform/VCD and build scripts.
