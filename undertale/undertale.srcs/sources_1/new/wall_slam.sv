module wall_slam (
    input logic frame_clk, Reset,
    input logic start,
    input logic [1:0] start_direction,
    input logic at_wall,
    output logic [1:0] direction,
    output logic fling, warning, spikes, done
);

/*
This is a moore FSM that controls the wall slam + spikes attack. It tells ball.sv when to push the player, 
tells the color mapper when to show the warning and spikes, and tells the top level when the bone wave can begin.

The order of the states is idle -> fling -> warn -> show spikes -> finish   
I defined the basic states and transitions using the same enumeration logic from lab 5 with the LC3 Controller. 


Idle: 
The FSM is waiting for the start signal 

Fling: 
ball.sv locks the player controls and flings the player into the wall in the requested direction. 
Once the player reaches it, it clears the frame counter and enters the warning state. 

Warning: 
Warning box indicates the region from where the bone spikes will protrude from. This box lasts 40 frames. 

Spikes: 
Tells color mapper to draw the spikes and check collision detection. 

Done: 
The top level sees that the slam finished.
*/



enum logic [2:0] {
IDLE,
FLING,
WARNING,
SPIKES,
DONE
} state;   
logic [5:0] slam_frames;
    //These assignments are a continous check where if the current state corresponds to that signal, the assignment changes to reflect it. 
    assign fling = (state == FLING);
    assign warning = (state == WARNING);
    assign spikes = (state == SPIKES);
    assign done = (state == DONE);



    always_ff @(posedge frame_clk or posedge Reset) begin
    if(Reset)begin
    state <= IDLE;
    direction <= 2'd0;
    slam_frames <= 5'd0;
    end

    else begin
    case(state)
    IDLE:begin
        if(start)begin
        direction <= start_direction;
        state <= FLING;
        end
        end

    FLING:begin
        if(at_wall)begin
        slam_frames <= 5'd0;
        state <= WARNING;
        end
    end

    WARNING:begin
        if(slam_frames == 6'd39)begin
        slam_frames <= 5'd0;
        state <= SPIKES;
        end
        
        else
        slam_frames <= slam_frames + 5'd1;
        end

    SPIKES:begin
        if(slam_frames == 5'd23)begin
        slam_frames <= 5'd0;
        state <= DONE;
        end
        else
        slam_frames <= slam_frames + 5'd1;
        end

    DONE:state <= IDLE;

    default:state <= IDLE;
    
    endcase
    
    
    end
end

endmodule
