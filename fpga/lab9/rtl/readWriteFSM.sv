module readWriteFSM(
	input logic clock, readWriteRise,
	output logic readWriteSignal
);


typedef enum logic [1:0] {idle, write, read} stateType;

stateType presentState = idle, nextState;

always_ff @(posedge clock)
begin
	presentState <= nextState;
end

always_comb
begin
	case(presentState)
	
		idle:
			nextState <= write;
		write:
			if(!readWriteRise)
				nextState <= write;
			else
				nextState <= read;
		
		read:
			if(readWriteRise)
				nextState <= write;
			else
				nextState <= read;
		default:
			nextState <= idle;
			
	endcase
end

assign readWriteSignal = (presentState == write);



endmodule