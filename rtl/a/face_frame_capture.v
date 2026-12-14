// Fixed 8x8 decimation, one frozen 128x75 RGB-derived gray frame. Never backpressures video.
module face_frame_capture(input clk,rst_n,frame,de,input[11:0]x,y,input[23:0]rgb,
 input release_frame,read,input[13:0]address,output reg valid,output[7:0]data,
 output reg ready,fault,output reg[15:0]frame_id);
 reg capturing,bad;reg[13:0]count;reg[15:0]next_id;reg read_pending;
 wire sample=de&&x<1024&&y<600&&x[2:0]==0&&y[2:0]==0;
 wire[13:0]sample_address={y[9:3],7'd0}+{7'd0,x[9:3]};
 wire[7:0]gray={2'd0,rgb[23:18]}+{1'b0,rgb[15:9]}+{2'd0,rgb[7:2]};
 wire write=capturing&&sample&&!frame&&count<9600&&sample_address==count;
 face_word_ram #(.WIDTH(8),.DEPTH(9600),.AW(14))u_gray(.clk(clk),.we(write),.wa(count),.wd(gray),.ra(address),.rd(data));
 always @(posedge clk)begin
  if(!rst_n)begin capturing<=0;bad<=0;count<=0;next_id<=0;frame_id<=0;ready<=0;fault<=0;read_pending<=0;valid<=0;end
  else begin
   read_pending<=read&&ready&&address<9600;valid<=read_pending;
   if(read&&(!ready||address>=9600))fault<=1;
   if(release_frame)ready<=0;
   if(frame)begin
    next_id<=next_id+1'b1;
    if(capturing)begin
     capturing<=0;
     if(count==9600&&!bad)begin ready<=1;frame_id<=next_id;end else fault<=1;
    end else if(!ready)begin capturing<=1;count<=0;bad<=0;end
   end else if(capturing&&sample)begin
    if(count>=9600||sample_address!=count)begin bad<=1;fault<=1;end else count<=count+1'b1;
   end
  end
 end
endmodule
