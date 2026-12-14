// Combinational correction before an existing registered video stage; no extra pixel latency.
module rgb_auto_gain(input[23:0]I_rgb,input[6:0]I_gain,output[23:0]O_rgb);
 function[7:0]scale;input[7:0]v;input[6:0]g;reg[14:0]p;begin p=v*g;scale=(p>=15'd4096)?8'd255:p[11:4];end endfunction
 assign O_rgb={scale(I_rgb[23:16],I_gain),scale(I_rgb[15:8],I_gain),scale(I_rgb[7:0],I_gain)};
endmodule
