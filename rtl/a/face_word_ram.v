(* keep_hierarchy="true" *)module face_word_ram #(parameter WIDTH=24,DEPTH=9804,AW=14)(
 input clk,we,input[AW-1:0]wa,ra,input[WIDTH-1:0]wd,output reg[WIDTH-1:0]rd);
 (* ram_style="bram" *)reg[WIDTH-1:0]memory[0:DEPTH-1];
 always @(posedge clk)begin if(we)memory[wa]<=wd;rd<=memory[ra];end
endmodule
