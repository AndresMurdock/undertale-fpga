module wall_slam (
    input logic frame_clk, Reset,
    input logic start,
    input logic [1:0] start_direction,
    input logic at_wall,
    output logic [1:0] direction,
    output logic fling, warning, spikes, done
);

    localparam [2:0] IDLE = 3'd0, FLING = 3'd1, WARNING = 3'd2, SPIKES = 3'd3, DONE = 3'd4;

    logic [2:0] state;
    logic [5:0] slam_frames;

    assign fling = (state == FLING);
    assign warning = (state == WARNING);
    assign spikes = (state == SPIKES);
    assign done = (state == DONE);

    always_ff @(posedge frame_clk or posedge Reset) begin
        if (Reset) begin
            state <= IDLE;
            direction <= 2'd0;
            slam_frames <= 5'd0;
        end
        else begin
            case (state)
                IDLE: begin
                    if (start) begin
                        direction <= start_direction;
                        state <= FLING;
                    end
                end

                FLING: begin
                    if (at_wall) begin
                        slam_frames <= 5'd0;
                        state <= WARNING;
                    end
                end

                WARNING: begin
                    if (slam_frames == 6'd39) begin
                        slam_frames <= 5'd0;
                        state <= SPIKES;
                    end
                    else
                        slam_frames <= slam_frames + 5'd1;
                end

                SPIKES: begin
                    if (slam_frames == 5'd23) begin
                        slam_frames <= 5'd0;
                        state <= DONE;
                    end
                    else
                        slam_frames <= slam_frames + 5'd1;
                end

                DONE: state <= IDLE;

                default: state <= IDLE;
            endcase
        end
    end

endmodule
