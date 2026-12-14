// Serial fixed 24x24 LBP model-evaluation window kernel. No video pipeline or identity recognition.
// Integral coordinates include the zero top/left border; one outstanding read, response <=64 clocks.
module face_lbp_window #(parameter MODEL="assets/face_lbp_q24.hex",IW=128,IH=75)(
 input clk,rst_n,start,abort,input[7:0]window_x,window_y,
 output reg integral_read,output reg[7:0]integral_x,integral_y,
 input integral_valid,input[31:0]integral_data,
 output reg busy,done,passed,fault,output reg[1:0]reason,output reg[4:0]reject_stage,
 output reg weak_valid,output reg[7:0]weak_index,lbp_code,output reg signed[31:0]leaf_value,
 output reg stage_valid,output reg[4:0]stage_index,output reg signed[31:0]stage_score,
 output reg[31:0]cycles);
 (* ram_style="bram" *)reg[31:0]rom[0:1704];reg[10:0]rom_address;reg[31:0]rom_data;
 initial $readmemh(MODEL,rom);
 always @(posedge clk)rom_data<=rom[rom_address];
 localparam IDLE=0,SH_WAIT=1,SH_GET=2,TH_WAIT=3,TH_GET=4,WI_WAIT=5,WI_GET=6,FT_WAIT=7,FT_GET=8,
  C_REQUEST=9,C_WAIT=10,CODE=11,MASK_WAIT=12,MASK_GET=13,LEAF_WAIT=14,LEAF_GET=15,CHECK=16,DRAIN=17;
 reg[4:0]state,si;reg[7:0]wx,wy,wi;reg[15:0]remaining;reg[10:0]weak_base;
 reg signed[31:0]threshold,total;reg[4:0]fx,fy,fw,fh;reg[3:0]corner;reg[6:0]wait_count;
 reg[4:0]bit_index;
 // One reused rectangular-sum datapath. Integral bound:128*75*255 <2^22.
 // No reset on RAM; all sixteen words are written before every evaluation.
 (* ram_style="distributed" *)reg[21:0]grid[0:15];
 reg[21:0]grid_q,rect_acc,center;
 reg[3:0]block_index;reg[1:0]term_index;reg[7:0]serial_code;
 reg[3:0]base,grid_address;
 wire[21:0]rect_value=rect_acc+grid_q;
 always @*begin
 case(block_index)
 0:base=5;1:base=0;2:base=1;3:base=2;4:base=6;
 5:base=10;6:base=9;7:base=8;default:base=4;
 endcase
 case(term_index)0:grid_address=base;1:grid_address=base+1'b1;
 2:grid_address=base+4'd4;default:grid_address=base+4'd5;endcase
 end
 always @(posedge clk)begin
  if(state==C_WAIT&&integral_valid)grid[corner]<=integral_data[21:0];
  grid_q<=grid[grid_address];
 end
 localparam BOX_WAIT=18,BOX_ADD=19;
 reg[7:0]dx,dy;
 always @*begin
  case(corner[1:0])0:dx=0;1:dx={3'd0,fw};2:dx={2'd0,fw,1'b0};default:dx={2'd0,fw,1'b0}+{3'd0,fw};endcase
  case(corner[3:2])0:dy=0;1:dy={3'd0,fh};2:dy={2'd0,fh,1'b0};default:dy={2'd0,fh,1'b0}+{3'd0,fh};endcase
 end
 always @(posedge clk)begin
  if(!rst_n)begin
   state<=IDLE;busy<=0;done<=0;passed<=0;fault<=0;reason<=0;reject_stage<=0;
   integral_read<=0;integral_x<=0;integral_y<=0;rom_address<=0;cycles<=0;
   weak_valid<=0;stage_valid<=0;weak_index<=0;lbp_code<=0;leaf_value<=0;stage_index<=0;stage_score<=0;
   si<=0;wx<=0;wy<=0;wi<=0;remaining<=0;weak_base<=176;threshold<=0;total<=0;fx<=0;fy<=0;fw<=0;fh<=0;corner<=0;wait_count<=0;bit_index<=0;block_index<=0;term_index<=0;rect_acc<=0;center<=0;serial_code<=0;
  end else begin
   done<=0;integral_read<=0;weak_valid<=0;stage_valid<=0;
   if(busy)cycles<=cycles+1;
   if(busy&&state!=DRAIN&&(abort||cycles>=100000))begin
    state<=DRAIN;wait_count<=0;passed<=0;fault<=1;reason<=abort?3:1;
   end else case(state)
    IDLE:if(start)begin
     passed<=0;reason<=0;cycles<=0;reject_stage<=0;
     if(({1'b0,window_x}+9'd24)>IW||({1'b0,window_y}+9'd24)>IH)begin done<=1;reason<=2;end
     else begin busy<=1;wx<=window_x;wy<=window_y;si<=0;wi<=0;weak_base<=176;rom_address<=0;state<=SH_WAIT;end
    end
    SH_WAIT:state<=SH_GET;
    SH_GET:begin remaining<=rom_data[31:16];total<=0;rom_address<={5'd0,si,1'b0}+1'b1;state<=TH_WAIT;end
    TH_WAIT:state<=TH_GET;
    TH_GET:begin threshold<=$signed(rom_data);rom_address<=weak_base;state<=WI_WAIT;end
    WI_WAIT:state<=WI_GET;
    WI_GET:begin rom_address<=11'd40+rom_data[7:0];state<=FT_WAIT;end
    FT_WAIT:state<=FT_GET;
    FT_GET:begin fx<=rom_data[4:0];fy<=rom_data[9:5];fw<=rom_data[14:10];fh<=rom_data[19:15];corner<=0;state<=C_REQUEST;end
    C_REQUEST:begin integral_x<=wx+fx+dx;integral_y<=wy+fy+dy;integral_read<=1;wait_count<=0;state<=C_WAIT;end
    C_WAIT:if(integral_valid)begin
     
     if(corner==15)state<=CODE;else begin corner<=corner+1'b1;state<=C_REQUEST;end
    end else if(wait_count==63)begin state<=DRAIN;wait_count<=0;passed<=0;fault<=1;reason<=1;end else wait_count<=wait_count+1'b1;
    CODE:begin block_index<=0;term_index<=0;rect_acc<=0;serial_code<=0;state<=BOX_WAIT;end
    BOX_WAIT:state<=BOX_ADD;
    BOX_ADD:begin
     case(term_index)
      0:rect_acc<=grid_q;
      1,2:rect_acc<=rect_acc-grid_q;
      default:begin
       if(block_index==0)center<=rect_value;
       else serial_code[8-block_index]<=(rect_value>=center);
       if(block_index==8)begin
        lbp_code<={serial_code[7:1],(rect_value>=center)};
        bit_index<={serial_code[4:1],(rect_value>=center)};
        rom_address<=weak_base+11'd1+{8'd0,serial_code[7:5]};
        state<=MASK_WAIT;
       end else begin block_index<=block_index+1'b1;rect_acc<=0;term_index<=0;state<=BOX_WAIT;end
      end
     endcase
     if(term_index!=3)begin term_index<=term_index+1'b1;state<=BOX_WAIT;end
    end
    MASK_WAIT:state<=MASK_GET;
    MASK_GET:begin rom_address<=weak_base+(rom_data[bit_index]?11'd9:11'd10);state<=LEAF_WAIT;end
    LEAF_WAIT:state<=LEAF_GET;
    LEAF_GET:begin leaf_value<=$signed(rom_data);weak_index<=wi;weak_valid<=1;total<=total+$signed(rom_data);state<=CHECK;end
    CHECK:begin
     if(remaining==1)begin
      stage_index<=si;stage_score<=total;stage_valid<=1;
      if(total<threshold)begin passed<=0;reject_stage<=si;done<=1;busy<=0;state<=IDLE;end
      else if(si==19)begin passed<=1;reject_stage<=20;done<=1;busy<=0;state<=IDLE;end
      else begin si<=si+1'b1;wi<=wi+1'b1;weak_base<=weak_base+11'd11;rom_address<=({5'd0,si,1'b0}+11'd2);state<=SH_WAIT;end
     end else begin remaining<=remaining-1'b1;wi<=wi+1'b1;weak_base<=weak_base+11'd11;rom_address<=weak_base+11'd11;state<=WI_WAIT;end
    end
    DRAIN:if(wait_count==63)begin busy<=0;done<=1;state<=IDLE;end else wait_count<=wait_count+1'b1;
    default:state<=IDLE;
   endcase
  end
 end
endmodule

