module displayLogic(
input logic [3:0] disNum,
output logic [6:0] dispout);

always_comb
begin
	case(disNum)
		4'd0: dispout <= 7'b1000000;  // Display 0
      4'd1: dispout <= 7'b1111001;  // Display 1
      4'd2: dispout <= 7'b0100100;  // Display 2
      4'd3: dispout <= 7'b0110000;  // Display 3
      4'd4: dispout <= 7'b0011001;  // Display 4
      4'd5: dispout <= 7'b0010010;  // Display 5
      4'd6: dispout <= 7'b0000010;  // Display 6
      4'd7: dispout <= 7'b1111000;  // Display 7
      4'd8: dispout <= 7'b0000000;  // Display 8
      4'd9: dispout <= 7'b0010000;  // Display 9
      4'd10: dispout <= 7'b0001000;  // Display A
		default: dispout <= 7'b0111111;
	endcase
end
endmodule