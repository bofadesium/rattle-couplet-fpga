module ALU
(
	input logic [14:0] read_data_one, read_data_two, // sign_extended,
	input logic [2:0] alu_op,

	output logic [14:0] alu_result, magnitude,
	output logic zero,
	output logic overflow, sign
);

	always_comb
	begin
		// default assignments
		alu_result <= (15'd0);
		zero <= (1'b0);

		case(alu_op)
			3'b001: // add
				alu_result <= (read_data_one + read_data_two);
			3'b010: // subtract
				alu_result <= (read_data_one + (~read_data_two + 1));
			3'b100: // equal check
				alu_result <= (read_data_one == read_data_two);
			3'b101: // greater than check
				alu_result <= (read_data_one > read_data_two);
			3'b110: // less than check
				alu_result <= (read_data_one < read_data_two);
/*
			3'b111: // addi check
				alu_result <= (read_data_one + sign_extended);
*/
			default: // set to zero
				begin
				zero <= (0);
				alu_result <= (zero);
				end
		endcase
	end

	// overflow logic
	always_comb
	begin
		if((!read_data_one[14] && !read_data_two[14] && alu_result[14]) || (read_data_one[14] && read_data_two[14] && !alu_result[14]))
			overflow <= (1);
		else
			overflow <= (0);
	end

	// magnitude and sign logic
	always_comb
	begin
		if(alu_result[14] == 1)
		begin
			sign <= (1);
			magnitude <= (~alu_result + 1);
		end
		else
		begin
			sign <= (0);
			magnitude <= (alu_result);
		end
	end

endmodule
