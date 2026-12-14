// Build a frozen integral frame then scan a single 24px scale. Four bounded seed clusters, best supported cluster only.
module face_frame_worker #(parameter MODEL="assets/face_lbp_q24.hex",STEP=2,MIN_HITS=2)(
 input clk,rst_n,ready,input[15:0]frame_id,output reg release_frame,
 output gray_read,output[13:0]gray_address,input gray_valid,input[7:0]gray_data,
 output reg busy,done,box_valid,fault,output reg[15:0]result_frame_id,
 output reg[11:0]x0,y0,x1,y1,output reg[15:0]hits,raw_candidates,output reg[31:0]cycles);
 localparam IDLE=0,TOP=1,LEFT=2,REQUEST=3,WAIT_PIXEL=4,WRITE=5,LAUNCH=6,SCAN=7,FINISH=8,RETIRE=9;
 reg[3:0]state;reg[7:0]col,row,sx,sy;reg[21:0]row_sum,above;reg[7:0]pixel;
 reg[6:0]wait_count;reg[15:0]lease_id;
 wire kernel_read,kernel_done,kernel_pass,kernel_fault;wire[7:0]kx,ky;wire[1:0]kernel_reason;
 wire[21:0]integral_q;reg v0,v1;reg[13:0]wa,ra;reg[21:0]wd;reg we;
 wire kernel_start=state==LAUNCH;
 assign gray_read=state==REQUEST;
 assign gray_address={row-8'd1,7'd0}+{6'd0,(col-8'd1)};
 reg[7:0]seed_x[0:3],seed_y[0:3];reg[10:0]counts[0:3];
 reg[1:0]group_index,best_index,free_index;reg free_found;
 reg[10:0]best_count;
 wire[8:0]adx=(sx>=seed_x[group_index])?sx-seed_x[group_index]:seed_x[group_index]-sx;
 wire[8:0]ady=(sy>=seed_y[group_index])?sy-seed_y[group_index]:seed_y[group_index]-sy;
 localparam GROUP=10,ADVANCE=11,BEST=12;
 always @*begin
  we=0;wa=0;wd=0;ra=0;
  case(state)
   TOP:begin we=1;wa={6'd0,col};end
   LEFT:begin we=1;wa={row,7'd0}+row;end
   REQUEST,WAIT_PIXEL,WRITE:begin
    ra={(row-8'd1),7'd0}+(row-8'd1)+col;
    if(state==WRITE)begin we=1;wa={row,7'd0}+row+col;wd=above+row_sum+pixel;end
   end
   LAUNCH,SCAN:ra={ky,7'd0}+ky+kx;
   default:begin end
  endcase
 end
 face_word_ram #(.WIDTH(22)) u_integral(.clk(clk),.we(we),.wa(wa),.wd(wd),.ra(ra),.rd(integral_q));
 face_lbp_window #(.MODEL(MODEL))u_kernel(.clk(clk),.rst_n(rst_n),.start(kernel_start),.abort(1'b0),.window_x(sx),.window_y(sy),
 .integral_read(kernel_read),.integral_x(kx),.integral_y(ky),.integral_valid(v1),.integral_data({10'd0,integral_q}),
 .busy(),.done(kernel_done),.passed(kernel_pass),.fault(kernel_fault),.reason(kernel_reason),.reject_stage(),.weak_valid(),.weak_index(),.lbp_code(),.leaf_value(),.stage_valid(),.stage_index(),.stage_score(),.cycles());
 always @(posedge clk)begin
  if(!rst_n)begin v0<=0;v1<=0;end else begin v0<=kernel_read&&state==SCAN;v1<=v0;end
 end
 integer i;
 always @(posedge clk)begin
  if(!rst_n)begin
   state<=IDLE;col<=0;row<=0;sx<=0;sy<=0;row_sum<=0;above<=0;pixel<=0;wait_count<=0;lease_id<=0;
   release_frame<=0;busy<=0;done<=0;box_valid<=0;fault<=0;result_frame_id<=0;x0<=0;y0<=0;x1<=0;y1<=0;hits<=0;raw_candidates<=0;cycles<=0;group_index<=0;best_index<=0;free_index<=0;free_found<=0;best_count<=0;
   for(i=0;i<4;i=i+1)begin seed_x[i]<=0;seed_y[i]<=0;counts[i]<=0;end
  end else begin
   done<=0;release_frame<=0;
   if(busy)cycles<=cycles+1;
   case(state)
    IDLE:if(ready)begin
     busy<=1;lease_id<=frame_id;col<=0;cycles<=0;raw_candidates<=0;
     for(i=0;i<4;i=i+1)begin counts[i]<=0;end
     state<=TOP;
    end
    TOP:if(col==128)begin row<=1;col<=0;state<=LEFT;end else col<=col+1'b1;
    LEFT:begin col<=1;row_sum<=0;state<=REQUEST;end
    REQUEST:begin wait_count<=0;state<=WAIT_PIXEL;end
    WAIT_PIXEL:if(gray_valid)begin pixel<=gray_data;above<=integral_q;state<=WRITE;end
     else if(wait_count==63)begin fault<=1;box_valid<=0;hits<=0;result_frame_id<=lease_id;done<=1;busy<=0;release_frame<=1;state<=RETIRE;end
     else wait_count<=wait_count+1'b1;
    WRITE:begin
     row_sum<=row_sum+pixel;
     if(col==128)begin
      if(row==75)begin sx<=0;sy<=0;state<=LAUNCH;end else begin row<=row+1'b1;col<=0;state<=LEFT;end
     end else begin col<=col+1'b1;state<=REQUEST;end
    end
    LAUNCH:state<=SCAN;
    SCAN:if(kernel_done)begin
     if(kernel_fault||kernel_reason!=0)fault<=1;
     if(kernel_pass)begin
      raw_candidates<=raw_candidates+1'b1;group_index<=0;free_found<=0;state<=GROUP;
     end else state<=ADVANCE;
    end
    GROUP:begin
     if(counts[group_index]!=0&&adx<=4&&ady<=4)begin
      counts[group_index]<=counts[group_index]+1'b1;state<=ADVANCE;
     end else begin
      if(!free_found&&counts[group_index]==0)begin free_found<=1;free_index<=group_index;end
      if(group_index==3)begin
       if(free_found)begin seed_x[free_index]<=sx;seed_y[free_index]<=sy;counts[free_index]<=1;end
       else if(counts[group_index]==0)begin seed_x[group_index]<=sx;seed_y[group_index]<=sy;counts[group_index]<=1;end
       state<=ADVANCE;
      end else group_index<=group_index+1'b1;
     end
    end
    ADVANCE:begin
     if(sx+STEP>104)begin
      sx<=0;
      if(sy+STEP>51)begin group_index<=0;best_count<=0;best_index<=0;state<=BEST;end
      else begin sy<=sy+STEP;state<=LAUNCH;end
     end else begin sx<=sx+STEP;state<=LAUNCH;end
    end
    BEST:begin
     if(counts[group_index]>best_count)begin best_count<=counts[group_index];best_index<=group_index;end
     if(group_index==3)state<=FINISH;else group_index<=group_index+1'b1;
    end
    FINISH:begin
     busy<=0;done<=1;release_frame<=1;result_frame_id<=lease_id;hits<=best_count;box_valid<=best_count>=MIN_HITS;
     x0<={1'b0,seed_x[best_index],3'b0};y0<={1'b0,seed_y[best_index],3'b0};
     x1<=({1'b0,seed_x[best_index],3'b0}+12'd191);y1<=({1'b0,seed_y[best_index],3'b0}+12'd191);state<=RETIRE;
    end
    RETIRE:if(!ready)state<=IDLE;
    default:state<=IDLE;
   endcase
  end
 end
endmodule

