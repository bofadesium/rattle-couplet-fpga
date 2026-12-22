module dualDisplay(
input logic [5:0] inputValue,
output logic [6:0] disp1, disp2,
output logic neg);

logic [3:0] inDisp1, inDisp2;
logic [5:0] inValue = 6'b000000;

always_comb
begin
	if(inputValue[5] == 1'b1)
	begin
		inValue <= ~inputValue + 1'b1;
		neg <= 1'b1; //number is negative
	end
	else
	begin
		inValue <= inputValue;
		neg <= 1'b0; //number is positive
	end
end
	

always_comb
begin
	if (inValue >= 6'd10)
	begin
		inDisp2 <= inValue % (4'd10);
		inDisp1 <= inValue / (4'd10);
	end
	else
	begin
		inDisp1 <= 0;
		inDisp2 <= inValue;
	end
end

displayLogic display1(.disNum(inDisp1), .dispout(disp1));
displayLogic display2(.disNum(inDisp2), .dispout(disp2));


endmodule