module BUTTON_CONTROL(
	input logic  clock, wr_en, btn,
	output logic r_en, w_en
);

typedef enum logic [1:0] {Idle, write, read, waiting} stateType;

stateType presentState = Idle, nextState;

always_ff @(posedge clock)
begin
	presentState <= nextState;
end

always_comb
begin
	case(presentState)
	
		Idle:
			nextState <= waiting;
		
		write:
			nextState <= waiting;
		
		read:

			nextState <= waiting;
			
		waiting:
			if(wr_en && btn) begin
				nextState <= write; end
			else if(!wr_en && btn) begin
				nextState <= read; end
			else begin
				nextState = waiting; end	
			
		default:
			nextState <= Idle;
			
	endcase
end

	assign r_en = (presentState == read);
	assign w_en = (presentState == write);


endmodule
