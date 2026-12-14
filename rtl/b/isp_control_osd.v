`timescale 1ns/1ps
// Eight cells at y=560; level mode adds GAIN at y=576.
// Legacy mode has two stages; level mode has three, aligned by hdmi_mixer.
module isp_control_osd #(parameter LEVEL_CONTROL=0)(input I_clk,I_rst_n,I_frame,I_de,input [11:0] I_x,I_y,
 input [7:0] I_config,input [3:0] I_selected,input [17:0] I_levels,output [7:0] O_config,
 output O_hit,output [23:0] O_color);
 reg [7:0] config_active;reg [17:0] levels_active;reg [3:0] selected_active;
 assign O_config=config_active;
 integer n;
 always @(posedge I_clk or negedge I_rst_n)
  if(!I_rst_n)begin config_active<=8'hdf;levels_active<=18'h151fa;selected_active<=0;end
  else if(I_frame)begin
   levels_active<=I_levels;selected_active<=I_selected;
   if(LEVEL_CONTROL)begin for(n=0;n<8;n=n+1)config_active[n]<=|I_levels[n*2+:2];end
   else config_active<=I_config;
  end
 function [4:0]label_code;input [6:0] index;begin case(index)
    6'd0:label_code=4'd1;
    6'd1:label_code=4'd2;
    6'd2:label_code=4'd3;
    6'd3:label_code=4'd0;
    6'd8:label_code=4'd4;
    6'd9:label_code=4'd5;
    6'd10:label_code=4'd1;
    6'd11:label_code=4'd0;
    6'd16:label_code=4'd6;
    6'd17:label_code=4'd7;
    6'd18:label_code=4'd0;
    6'd19:label_code=4'd0;
    6'd24:label_code=4'd8;
    6'd25:label_code=4'd9;
    6'd26:label_code=4'd10;
    6'd27:label_code=4'd0;
    6'd32:label_code=4'd8;
    6'd33:label_code=4'd11;
    6'd34:label_code=4'd4;
    6'd35:label_code=4'd11;
    6'd40:label_code=4'd7;
    6'd41:label_code=4'd4;
    6'd42:label_code=4'd5;
    6'd43:label_code=4'd0;
    6'd48:label_code=4'd2;
    6'd49:label_code=4'd13;
    6'd50:label_code=4'd12;
    6'd51:label_code=4'd13;
    6'd56:label_code=4'd3;
    6'd57:label_code=4'd6;
    6'd58:label_code=4'd11;
    6'd59:label_code=4'd0;
    7'd64:label_code=5'd12;
    7'd65:label_code=5'd4;
    7'd66:label_code=5'd18;
    7'd67:label_code=5'd6;
    default:label_code=0;endcase end endfunction
 function [4:0]font_row;input [4:0] code;input [2:0] row;begin case({code,row})
    7'd8:font_row=5'd30;
    7'd9:font_row=5'd17;
    7'd10:font_row=5'd17;
    7'd11:font_row=5'd30;
    7'd12:font_row=5'd17;
    7'd13:font_row=5'd17;
    7'd14:font_row=5'd30;
    7'd16:font_row=5'd16;
    7'd17:font_row=5'd16;
    7'd18:font_row=5'd16;
    7'd19:font_row=5'd16;
    7'd20:font_row=5'd16;
    7'd21:font_row=5'd16;
    7'd22:font_row=5'd31;
    7'd24:font_row=5'd14;
    7'd25:font_row=5'd17;
    7'd26:font_row=5'd16;
    7'd27:font_row=5'd16;
    7'd28:font_row=5'd16;
    7'd29:font_row=5'd17;
    7'd30:font_row=5'd14;
    7'd32:font_row=5'd14;
    7'd33:font_row=5'd17;
    7'd34:font_row=5'd17;
    7'd35:font_row=5'd31;
    7'd36:font_row=5'd17;
    7'd37:font_row=5'd17;
    7'd38:font_row=5'd17;
    7'd40:font_row=5'd17;
    7'd41:font_row=5'd17;
    7'd42:font_row=5'd17;
    7'd43:font_row=5'd21;
    7'd44:font_row=5'd21;
    7'd45:font_row=5'd21;
    7'd46:font_row=5'd10;
    7'd48:font_row=5'd17;
    7'd49:font_row=5'd25;
    7'd50:font_row=5'd21;
    7'd51:font_row=5'd19;
    7'd52:font_row=5'd17;
    7'd53:font_row=5'd17;
    7'd54:font_row=5'd17;
    7'd56:font_row=5'd30;
    7'd57:font_row=5'd17;
    7'd58:font_row=5'd17;
    7'd59:font_row=5'd30;
    7'd60:font_row=5'd20;
    7'd61:font_row=5'd18;
    7'd62:font_row=5'd17;
    7'd64:font_row=5'd15;
    7'd65:font_row=5'd16;
    7'd66:font_row=5'd16;
    7'd67:font_row=5'd14;
    7'd68:font_row=5'd1;
    7'd69:font_row=5'd1;
    7'd70:font_row=5'd30;
    7'd72:font_row=5'd17;
    7'd73:font_row=5'd17;
    7'd74:font_row=5'd17;
    7'd75:font_row=5'd31;
    7'd76:font_row=5'd17;
    7'd77:font_row=5'd17;
    7'd78:font_row=5'd17;
    7'd80:font_row=5'd30;
    7'd81:font_row=5'd17;
    7'd82:font_row=5'd17;
    7'd83:font_row=5'd30;
    7'd84:font_row=5'd16;
    7'd85:font_row=5'd16;
    7'd86:font_row=5'd16;
    7'd88:font_row=5'd31;
    7'd89:font_row=5'd4;
    7'd90:font_row=5'd4;
    7'd91:font_row=5'd4;
    7'd92:font_row=5'd4;
    7'd93:font_row=5'd4;
    7'd94:font_row=5'd4;
    7'd96:font_row=5'd14;
    7'd97:font_row=5'd17;
    7'd98:font_row=5'd16;
    7'd99:font_row=5'd23;
    7'd100:font_row=5'd17;
    7'd101:font_row=5'd17;
    7'd102:font_row=5'd15;
    7'd104:font_row=5'd14;
    7'd105:font_row=5'd17;
    7'd106:font_row=5'd17;
    7'd107:font_row=5'd17;
    7'd108:font_row=5'd17;
    7'd109:font_row=5'd17;
    7'd110:font_row=5'd14;
    7'd112:font_row=5'd14;
    7'd113:font_row=5'd17;
    7'd114:font_row=5'd19;
    7'd115:font_row=5'd21;
    7'd116:font_row=5'd25;
    7'd117:font_row=5'd17;
    7'd118:font_row=5'd14;
    7'd120:font_row=5'd4;
    7'd121:font_row=5'd12;
    7'd122:font_row=5'd4;
    7'd123:font_row=5'd4;
    7'd124:font_row=5'd4;
    7'd125:font_row=5'd4;
    7'd126:font_row=5'd14;
    8'd128:font_row=5'd14;
    8'd129:font_row=5'd17;
    8'd130:font_row=5'd1;
    8'd131:font_row=5'd2;
    8'd132:font_row=5'd4;
    8'd133:font_row=5'd8;
    8'd134:font_row=5'd31;
    8'd136:font_row=5'd30;
    8'd137:font_row=5'd1;
    8'd138:font_row=5'd1;
    8'd139:font_row=5'd14;
    8'd140:font_row=5'd1;
    8'd141:font_row=5'd1;
    8'd142:font_row=5'd30;
    8'd144:font_row=5'd14;
    8'd145:font_row=5'd4;
    8'd146:font_row=5'd4;
    8'd147:font_row=5'd4;
    8'd148:font_row=5'd4;
    8'd149:font_row=5'd4;
    8'd150:font_row=5'd14;
    default:font_row=0;endcase end endfunction
 (* keep="true" *) reg active1,active2,on1,on2,selected1,selected2,edge1,edge2;
 (* keep="true" *) reg [4:0] code1;
 (* keep="true" *) reg [2:0] row1,col1,col2;
 (* keep="true" *) reg [4:0] pixels2;
 wire second_row=LEVEL_CONTROL && I_y[11:4]==8'd36;
 wire [3:0] cell_index=second_row ? 4'd8 : {1'b0,I_x[9:7]};
 wire [1:0] cell_level=levels_active[cell_index*2+:2];
 wire legacy_on=(I_x[9:7]==3'd0 && config_active[0]) ||
                (I_x[9:7]==3'd1 && config_active[1]) ||
                (I_x[9:7]==3'd2 && config_active[2]) ||
                (I_x[9:7]==3'd3 && config_active[3]) ||
                (I_x[9:7]==3'd4 && config_active[4]) ||
                (I_x[9:7]==3'd5 && config_active[5]) ||
                (I_x[9:7]==3'd6 && config_active[6]) ||
                (I_x[9:7]==3'd7 && config_active[7]);
 wire cell_on=LEVEL_CONTROL ? |cell_level : legacy_on;
 wire [4:0] status_code=LEVEL_CONTROL ? (5'd14+{3'b0,cell_level}) : (cell_on ? 5'd15 : 5'd14);
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin active1<=0;active2<=0;on1<=0;on2<=0;selected1<=0;selected2<=0;edge1<=0;edge2<=0;code1<=0;row1<=0;col1<=0;col2<=0;pixels2<=0;end
  else begin
   active1<=I_de && ((!I_x[11] && !I_x[10] && I_y[11:4]==8'd35) || (second_row && I_x[11:7]==0));
   code1<=I_x[6:4]==5 ? status_code : label_code({cell_index,I_x[6:4]});
   row1<=I_y[3:1];col1<=I_x[3:1];on1<=cell_on;selected1<=selected_active==cell_index;
   edge1<=I_y[3:0]==0 || I_y[3:0]==15 || I_x[6:0]==0 || I_x[6:0]==127;
   active2<=active1;pixels2<=font_row(code1,row1);col2<=col1;on2<=on1;selected2<=selected1;edge2<=edge1;
  end
 end
 wire text_on=col2<5 && pixels2[4-col2];
 // Separate font-bit selection from final colour selection for bounded depth.
 reg active3,text3,on3,selected_edge3;
 always @(posedge I_clk or negedge I_rst_n)
  if(!I_rst_n)begin active3<=0;text3<=0;on3<=0;selected_edge3<=0;end
  else begin active3<=active2;text3<=text_on;on3<=on2;selected_edge3<=selected2 && edge2;end
 assign O_hit=LEVEL_CONTROL ? active3 : active2;
 assign O_color=LEVEL_CONTROL ? (selected_edge3 ? 24'hffff00 : text3 ? (on3 ? 24'h50ff70 : 24'hff6060) : 24'h101820) :
                               ((selected2 && edge2) ? 24'hffff00 : text_on ? (on2 ? 24'h50ff70 : 24'hff6060) : 24'h101820);
endmodule
