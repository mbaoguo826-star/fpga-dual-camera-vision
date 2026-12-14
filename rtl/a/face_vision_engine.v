// Passive camera-display tap, one captured frame at a time, no ready/backpressure output.
module face_vision_engine #(parameter MODEL="assets/face_lbp_q24.hex")(
 input clk,rst_n,frame,de,input[11:0]x,y,input[23:0]rgb,
 output done,box_valid,fault,output[15:0]result_frame_id,hits,raw_candidates,
 output[11:0]x0,y0,x1,y1,output[31:0]cycles);
 wire ready,release_frame,read,valid,capture_fault,worker_fault;wire[15:0]frame_id;wire[13:0]address;wire[7:0]data;
 face_frame_capture u_capture(.clk(clk),.rst_n(rst_n),.frame(frame),.de(de),.x(x),.y(y),.rgb(rgb),.release_frame(release_frame),.read(read),.address(address),.valid(valid),.data(data),.ready(ready),.fault(capture_fault),.frame_id(frame_id));
 face_frame_worker #(.MODEL(MODEL))u_worker(.clk(clk),.rst_n(rst_n),.ready(ready),.frame_id(frame_id),.release_frame(release_frame),.gray_read(read),.gray_address(address),.gray_valid(valid),.gray_data(data),.busy(),.done(done),.box_valid(box_valid),.fault(worker_fault),.result_frame_id(result_frame_id),.x0(x0),.y0(y0),.x1(x1),.y1(y1),.hits(hits),.raw_candidates(raw_candidates),.cycles(cycles));
 assign fault=capture_fault|worker_fault;
endmodule

