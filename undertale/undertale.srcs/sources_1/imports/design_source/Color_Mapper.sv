//-------------------------------------------------------------------------
//    Color_Mapper.sv                                                    --
//    Stephen Kempf                                                      --
//    3-1-06                                                             --
//                                                                       --
//    Modified by David Kesler  07-16-2008                               --
//    Translated by Joe Meng    07-07-2013                               --
//    Modified by Zuofu Cheng   08-19-2023                               --
//                                                                       --
//    Fall 2023 Distribution                                             --
//                                                                       --
//    For use with ECE 385 USB + HDMI                                    --
//    University of Illinois ECE Department                              --
//-------------------------------------------------------------------------
/*
Color Mapper has three different jobs: 
1. Decide the color of each pixel on the screen. 
2. Handle collision detection. 
3. Keep track of timing and player Health Points. 
*/ 

module  color_mapper ( input  logic [9:0] BallX, BallY, DrawX, DrawY, Ball_size, BoneX,
                       input  logic attack_started, wave_filled, frame_clk, Reset, 
                       input logic [1:0] slam_direction,
                       input logic slam_warning, slam_spikes,
                       output logic [5:0] arena_expand_offset, arena_top_offset,
                       output logic [3:0]  Red, Green, Blue, 
                       output logic attack3_resizing, attack3_active, 
                       output logic stop_bone_recycle);

    //Display ball, arena, bone, health object flags. 
    logic ball_on, arena_on, bone_on, health_on, health_fill, attack1_active, head_on; 
    
    //Collision Detection and timing signals. 
	logic player_hit, flash_phase; 
	logic [4:0] flash_timer;
	logic [3:0] flash_count; 
	logic [6:0] player_hp; 
	logic player_hit_coolDown, game_over; 
  
    logic [9:0] attack1_frames; 
    
    // Attack 2 timing and position signals
    logic [6:0] minion_fly_timer;
    logic [9:0] left_head_X, right_head_X, top_head_Y, bottom_head_Y; 
    logic heads_visible; 
    logic [4:0] travel_frames;
    logic [5:0] offset;
    logic beam_on, beam_active; 
    logic beam_hit, bone_hit;
    logic slam_warning_on, slam_spikes_on, slam_tooth_on, slam_hit;
    logic inside_slam_arena, slam_side_edge;
    logic [9:0] draw_wall_depth, ball_wall_depth;
    localparam [9:0] SLAM_SPIKE_DEPTH = 10'd52;
    localparam [9:0] SLAM_SPIKE_LAST_ROW = SLAM_SPIKE_DEPTH - 10'd1;
    logic [2:0] slam_column;
    logic [2:0] slam_tip_row;
    logic [1:0] beam_volley;
    logic [6:0] beam_fire_frame, beam_end_frame;
    logic first_head_on, first_beam_on, first_beam_hit;
    logic head_pixel, beam_pixel, beam_collision;
    logic signed [11:0] draw_diag_right, draw_diag_left;
    logic signed [11:0] ball_diag_right, ball_diag_left;

    //Arena resizing signals
    logic [5:0] target_expand_offset; // What the final target offset is.
    logic request_expansion; 
    logic [1:0] resize_counter;  //Used to space out the animation
    assign attack3_resizing = request_expansion && (arena_expand_offset != target_expand_offset);
    

    //Attack3 instance output signals. 
    logic start, start2, jump_bone_on, jump_bone_hit;
    logic launch_pair, attack3_done;
    assign attack3_active = request_expansion && (arena_expand_offset==target_expand_offset) && !attack3_done;
    logic [3:0] jump_count;
    logic [5:0] jump_wait;

    //First pair
    logic busy_left1, done_left1, top_on_left1, bottom_on_left1, top_blue_on_left1, bottom_blue_on_left1;
    logic [9:0] bone_x_left1, top_y_on_left1, bottom_y_on_left1; 

    logic busy_right1, done_right1, top_on_right1, bottom_on_right1, top_blue_on_right1, bottom_blue_on_right1;
    logic [9:0] bone_x_right1, top_y_on_right1, bottom_y_on_right1; 
    
    //Second pair 
    logic busy_left2, top_on_left2, bottom_on_left2;
    logic [9:0] bone_x_left2, top_y_on_left2, bottom_y_on_left2;

    logic busy_right2, top_on_right2, bottom_on_right2;
    logic [9:0] bone_x_right2, top_y_on_right2, bottom_y_on_right2;


    //Attack 1 timing logic stops the bonewave after 300 frames, keeps track of if the attack is still going. 
    assign stop_bone_recycle = (attack1_frames >= 10'd300);
    assign attack1_active = attack_started && (BoneX < 10'd567);
    
    //Attack 2 frame counter is also used to change the position of the heads and maxes out at 24 before stopping.   
    assign travel_frames = (minion_fly_timer < 7'd24) ? minion_fly_timer[4:0] : 5'd24;
    assign offset = travel_frames;
    assign left_head_X = 10'd185 + offset;
    assign right_head_X = 10'd455 - offset;
    assign top_head_Y = 10'd173 + offset;
    assign bottom_head_Y = 10'd443 - offset;
    assign beam_fire_frame = (beam_volley == 2'd2) ? 7'd56 : 7'd32;
    assign beam_end_frame  = (beam_volley == 2'd2) ? 7'd86 : 7'd62;

    //Only draw the heads when attack 1 has finished AND the pixel is within one of the bounds of the 4 heads. 
    assign heads_visible = stop_bone_recycle && (BoneX >= 10'd426) && (beam_volley != 2'd3);
    assign first_head_on = (
    // Left head
    ((DrawX >= left_head_X - 10'd24) && (DrawX <= left_head_X + 10'd24) &&
     (DrawY >= 10'd238) && (DrawY <= 10'd286)) ||

    // Right head
    ((DrawX >= right_head_X - 10'd24) && (DrawX <= right_head_X + 10'd24) &&
     (DrawY >= 10'd330) && (DrawY <= 10'd378)) ||

    // Top head
    ((DrawX >= 10'd250) && (DrawX <= 10'd298) &&
     (DrawY >= top_head_Y - 10'd24) && (DrawY <= top_head_Y + 10'd24)) ||

    // Bottom head
    ((DrawX >= 10'd342) && (DrawX <= 10'd390) &&
     (DrawY >= bottom_head_Y - 10'd24) && (DrawY <= bottom_head_Y + 10'd24))
);


    //Enable the first beam attack when bone wave is over (567+) and check if pixel is inside our beam ranges (49 pixels wide/tall)
    assign beam_active = heads_visible && (BoneX >= 10'd567) && (minion_fly_timer >= beam_fire_frame) && (minion_fly_timer < beam_end_frame);
    assign first_beam_on = (
    // Left head fires right
    ((DrawX >= 10'd233) && (DrawX <= 10'd639) &&
     (DrawY >= 10'd238) && (DrawY <= 10'd286)) ||

    // Right head fires left
    ((DrawX <= 10'd407) &&
     (DrawY >= 10'd330) && (DrawY <= 10'd378)) ||

    // Top head fires down
    ((DrawX >= 10'd250) && (DrawX <= 10'd298) &&
     (DrawY >= 10'd221) && (DrawY <= 10'd479)) ||

    // Bottom head fires up
    ((DrawX >= 10'd342) && (DrawX <= 10'd390) &&
     (DrawY <= 10'd395))
);


assign player_hit = bone_hit || beam_hit || slam_hit || jump_bone_hit;

   //  beam collision detection
   assign first_beam_hit = (
    ((int'(BallY) + int'(Ball_size) >= 238) && (int'(BallY) - int'(Ball_size) <= 286)) ||
    ((int'(BallY) + int'(Ball_size) >= 330) && (int'(BallY) - int'(Ball_size) <= 378)) ||
    ((int'(BallX) + int'(Ball_size) >= 250) && (int'(BallX) - int'(Ball_size) <= 298)) ||
    ((int'(BallX) + int'(Ball_size) >= 342) && (int'(BallX) - int'(Ball_size) <= 390))
);

//attack3 assignments. 
assign launch_pair = attack3_active && (jump_count < 4'd8) && (jump_wait == 6'd0);
assign start = launch_pair && !jump_count[0] && !busy_left1 && !busy_right1;
assign start2 = launch_pair && jump_count[0] && !busy_left2 && !busy_right2;







/*
This block manages the resizing of arena from a square to a rectangle during different attack phases. 
Attack Phases that require a rectangle arena can request an expansion, which will set the target offset to 40 pixels.
To animate the resizing, we need to update the horizontal bounds by changing them gradually.

- arena_expand_offset measures how far we've currently expanded. 
- target_expand_offset is the final distance we want to expand to.
- resize_counter is used for timing the animation of the borders changing
*/

    //Lower the ceiling 3 pixels for every 2 pixels the sides move.
    assign arena_top_offset = arena_expand_offset + (arena_expand_offset >> 1);

always_comb begin
    target_expand_offset = 6'd0; //Defaults
     

    if(request_expansion) begin
        target_expand_offset = 6'd40;
    end

end


always_ff @(posedge frame_clk or posedge Reset) begin
if(Reset)begin
    arena_expand_offset <= 6'd0;
    resize_counter <= 2'd0; 
end

//Target reached so hold that value and reset the counter. 
else if(arena_expand_offset == target_expand_offset)begin
    arena_expand_offset <= target_expand_offset; 
     resize_counter <= 2'd0;
end

//Move the walls every third frame while the arena is resizing.
else if(arena_expand_offset != target_expand_offset && resize_counter == 2'd2)begin
    resize_counter <= 2'd0;    

    if(arena_expand_offset < target_expand_offset)begin
    arena_expand_offset <= arena_expand_offset + 6'd2;
    end

    else begin
    arena_expand_offset <= arena_expand_offset - 6'd2;
    end
end

else begin  
resize_counter <= resize_counter +1; 
end



end



// Wall bones have two rounded tips and a straight four-pixel shaft.
function automatic logic bone_shape(input logic [2:0] column, input logic [2:0] tip_row);
    case (tip_row)
        3'd0: bone_shape = (column >= 3'd1 && column <= 3'd2) ||
                          (column >= 3'd5 && column <= 3'd6);
        3'd1, 3'd2, 3'd3: bone_shape = (column >= 3'd1 && column <= 3'd6);
        default: bone_shape = (column >= 3'd2 && column <= 3'd5);
    endcase
endfunction

// Measure depth inward from the selected wall. The warning and spikes
// share this strip, which keeps the visible danger area and hit check aligned.
always_comb begin
    draw_wall_depth = 10'd0;
    ball_wall_depth = 10'd0;

    if (slam_direction == 2'd0 || slam_direction == 2'd1) begin
        slam_column = DrawX[2:0] - 3'd2;
        slam_side_edge = (DrawX <= 10'd243 || DrawX >= 10'd397);
    end
    else begin
        slam_column = DrawY[2:0] - 3'd6;
        slam_side_edge = (DrawY <= 10'd231 || DrawY >= 10'd385);
    end

    case (slam_direction)
        2'd0: begin // Down
            draw_wall_depth = 10'd386 - DrawY;
            ball_wall_depth = 10'd386 - BallY;
        end
        2'd1: begin // Up
            draw_wall_depth = DrawY - 10'd230;
            ball_wall_depth = BallY - 10'd230;
        end
        2'd2: begin // Left
            draw_wall_depth = DrawX - 10'd242;
            ball_wall_depth = BallX - 10'd242;
        end
        2'd3: begin // Right
            draw_wall_depth = 10'd398 - DrawX;
            ball_wall_depth = 10'd398 - BallX;
        end
        default: begin end
    endcase
end

assign inside_slam_arena = (DrawX >= 10'd242 && DrawX <= 10'd398) &&
                           (DrawY >= 10'd230 && DrawY <= 10'd386);
assign slam_warning_on = slam_warning && inside_slam_arena &&
                        (draw_wall_depth < SLAM_SPIKE_DEPTH) &&
                        (draw_wall_depth < 10'd2 ||
                         draw_wall_depth >= SLAM_SPIKE_DEPTH - 10'd2 || slam_side_edge);
assign slam_spikes_on = slam_spikes && inside_slam_arena &&
                       (draw_wall_depth < SLAM_SPIKE_DEPTH);
// Use the four rows nearest the tip for the cap, then repeat the shaft.
assign slam_tip_row = (draw_wall_depth >= SLAM_SPIKE_LAST_ROW - 10'd3)
                    ? SLAM_SPIKE_LAST_ROW[2:0] - draw_wall_depth[2:0] : 3'd4;
assign slam_tooth_on = slam_spikes_on && bone_shape(slam_column, slam_tip_row);
assign slam_hit = slam_spikes &&
                  ({1'b0, ball_wall_depth} <= {1'b0, SLAM_SPIKE_LAST_ROW} + {1'b0, Ball_size});

// Both diagonals pass through the arena center at (320, 308).
assign draw_diag_right = $signed({2'b00, DrawY}) -
                         $signed({2'b00, DrawX}) + 12'sd12;
assign draw_diag_left  = $signed({2'b00, DrawX}) +
                         $signed({2'b00, DrawY}) - 12'sd628;
assign ball_diag_right = $signed({2'b00, BallY}) -
                         $signed({2'b00, BallX}) + 12'sd12;
assign ball_diag_left  = $signed({2'b00, BallX}) +
                         $signed({2'b00, BallY}) - 12'sd628;

always_comb begin
    head_pixel     = 1'b0;
    beam_pixel     = 1'b0;
    beam_collision = 1'b0;

    case (beam_volley)
        2'd0: begin
            head_pixel= first_head_on;
            beam_pixel = first_beam_on;
            beam_collision = first_beam_hit;
        end

        2'd1: begin
            // Two heads approach the arena from the upper corners.
        head_pixel =
        (((DrawY >= top_head_Y - 10'd24) && (DrawY <= top_head_Y + 10'd24)) ||
        ((DrawY >= bottom_head_Y - 10'd24) && (DrawY <= bottom_head_Y + 10'd24))) &&
        (((DrawX >= left_head_X - 10'd24) && (DrawX <= left_head_X + 10'd24)) ||
        ((DrawX >= right_head_X - 10'd24) && (DrawX <= right_head_X + 10'd24)));

            beam_pixel =
                (DrawX <= 10'd639) &&
                (DrawY >= 10'd221) && (DrawY <= 10'd395) &&
                (((draw_diag_right >= -12'sd24) &&
                  (draw_diag_right <=  12'sd24)) ||
                 ((draw_diag_left  >= -12'sd24) &&
                  (draw_diag_left  <=  12'sd24)));

            // The radius-6 player extends 8 units along X+Y or Y-X.
            beam_collision =
                ((ball_diag_right >= -12'sd32) &&
                 (ball_diag_right <=  12'sd32)) ||
                ((ball_diag_left  >= -12'sd32) &&
                 (ball_diag_left  <=  12'sd32));
        end

        2'd2: begin
            // The emitter and beam share the lower arena's Y bounds.
            head_pixel = (((DrawX >= left_head_X - 10'd24) && (DrawX <= left_head_X + 10'd24)) ||
        ((DrawX >= right_head_X - 10'd24) && (DrawX <= right_head_X + 10'd24))) &&
        (DrawY >= 10'd289) && (DrawY <= 10'd386);

            beam_pixel =
                (DrawX >= 10'd233) && (DrawX <= 10'd407) &&
                (DrawY >= 10'd289) && (DrawY <= 10'd386);

            beam_collision =
                (int'(BallY) + int'(Ball_size) >= 289) &&
                (int'(BallY) - int'(Ball_size) <= 386);
        end

        default: begin
            head_pixel     = 1'b0;
            beam_pixel     = 1'b0;
            beam_collision = 1'b0;
        end
    endcase
end

assign head_on  = heads_visible && head_pixel;
assign beam_on  = beam_active && beam_pixel;
assign beam_hit = beam_active && beam_collision;


     /* 
     Generates (pixelated) circle by using the standard circle formula. This causes the synthesis tool to use up three
     of the 120 available multipliers on the chip!  Since the multiplicants are required to be signed,
	we have to first cast them from logic to int (signed by default) before they are multiplied). */	  
    int DistX, DistY, Size;
    assign DistX = DrawX - BallX;
    assign DistY = DrawY - BallY;
    assign Size = Ball_size;
  
    always_comb
    begin:Ball_on_proc
        if ( (DistX*DistX + DistY*DistY) <= (Size * Size) )
            ball_on = 1'b1;
        else 
            ball_on = 1'b0;
     end 
  
/*  
Creates the square arena by checking if the current pixel is inside the four walls of the arena we define.  
  
Arena Outer Square Size is roughly 165 x 165 pixels while the inner is 157 x 157
Outer Square Dimensions:   
  X:[238,402]
  Y:[226,390]

Inner Square Dimensions:   
  X: [242,398]
  Y: [230,386]
*/     
    always_comb
    begin:arena_on_proc
    if ((DrawX >= 238-arena_expand_offset && DrawX <= 402+arena_expand_offset) &&
        (DrawY >= 226+arena_top_offset && DrawY <= 390) &&
        (DrawX < 242-arena_expand_offset || DrawX > 398+arena_expand_offset || DrawY < 230+arena_top_offset || DrawY > 386))
    arena_on = 1'b1;
else
    arena_on = 1'b0;
     end 


/*Draws the player health bar under the arena by checking if the current pixel is inside the bar AND if the health bar is filled.

Health bar dimensions: 92 pixels wide and 10 pixels tall. 
X: [274,365]
Y: [402,411]
Each column of the health bar represents one health point. 

health_filled measures the distance of the current pixel to the left edge of the bar to track loss of health. 
*/
    always_comb
    begin: health_on_proc
    health_on = 1'b0; 
    if ((DrawX >= 274 && DrawX <= 365) && (DrawY >= 402 && DrawY <= 411))   
    health_on = 1'b1; 
    health_fill = health_on && ((DrawX - 10'd274) < player_hp);   
    end

/*
This creates all 8 different pairs of bones in attack 1 and creates two flags alongside. 

- bone_on checks whether the current pixel is inside one of the bone rectangles. 
- bone_hit checks the player's center + radius to detect collision with one of the bone pairs. 

Every bone pair is 8 pixels wide and spaced 24 pixels apart from the next pair. 
- gap_y sets how large the gap between each bone pair is. The top bone is determined by gap_y where gap_y - 23 is the top bone and gap_y + 23 is the bottom edge
for a total 44 pixel gap. 

For collision detection we determine the closest point to the player's center and check if that point is inside the radius of the player. 

*/    
int pair_x, gap_y;
int boneRight, boneLeft, distX, distY, closestX, closestY; //Signed variables for collision detection math. 

always_comb begin : bone_on_proc
    bone_on = 1'b0; //Defaults
    bone_hit = 1'b0; 
    pair_x = 0;
    gap_y = 308;
    boneRight =0; 
    boneLeft = 0; 
    distX = 0; 
    distY = 0; 
    closestX =0; 
    closestY = 0;   
  
    for (int i = 0; i < 8; i = i + 1) begin
        pair_x = int'(BoneX) - i * 24;
        
// Only recycle pairs after the initial entrance is complete.
if (wave_filled && pair_x < 234)
    pair_x = pair_x + 192;
    
        // Fixed gap heights create the wave.
    case (i)
    0: gap_y = 309;
    1: gap_y = 296;
    2: gap_y = 283;
    3: gap_y = 270;
    4: gap_y = 283;
    5: gap_y = 296;
    6: gap_y = 309;
    7: gap_y = 322;
    default: gap_y = 296;
endcase     

        // Clip to the arena and check this pair's rectangles.
        if(attack1_active && (DrawX>=242 && DrawX<=398) && (DrawY>=230 && DrawY<=386) && (int'(DrawX)>=pair_x && int'(DrawX)<=pair_x + 7) && ((int'(DrawY)<=gap_y - 23) || (int'(DrawY)>=gap_y + 22))) begin
        if (((int'(DrawX)>=pair_x + 1 && int'(DrawX)<=pair_x + 6) || (int'(DrawY)>=gap_y - 25 && int'(DrawY)<=gap_y - 23) || (int'(DrawY)>=gap_y + 22 && int'(DrawY)<=gap_y + 24)) &&
        ((int'(DrawY)!=gap_y - 23 && int'(DrawY)!=gap_y + 22) || (int'(DrawX)>=pair_x + 1 && int'(DrawX)<=pair_x + 2) || (int'(DrawX)>=pair_x + 5 && int'(DrawX)<=pair_x + 6)))
        bone_on = 1'b1;
        end
         
        // Collision Detection Math, using circular hit box and clamping with temporary closest position updates.     
        if (attack1_active && (pair_x <= 398) && (pair_x + 7 >= 242)) begin

    // Clip the bone's horizontal edges to the arena.
    boneLeft = pair_x;
    if (boneLeft < 242)
        boneLeft = 242;

    boneRight = pair_x + 7;
    if (boneRight > 398)
        boneRight = 398;

    // Closest X is shared by the upper and lower bones.
    closestX = int'(BallX);
    if (closestX < boneLeft)
        closestX = boneLeft;
    else if (closestX > boneRight)
        closestX = boneRight;

    distX = int'(BallX) - closestX;

    // Upper bone: Y = 230 through gap_y - 23.
    closestY = int'(BallY);
    if (closestY < 230)
        closestY = 230;
    else if (closestY > gap_y - 23)
        closestY = gap_y - 23;

    distY = int'(BallY) - closestY;

    if ((distX * distX + distY * distY) <= (Size * Size))
        bone_hit = 1'b1;

    // Lower bone: Y = gap_y + 22 through 386.
    closestY = int'(BallY);
    if (closestY < gap_y + 22)
        closestY = gap_y + 22;
    else if (closestY > 386)
        closestY = 386;

    distY = int'(BallY) - closestY;

    if ((distX * distX + distY * distY) <= (Size * Size))
        bone_hit = 1'b1;
end
    end  
end   

/*
This block uses the player_hit signal from the bone and beam attacks to control the player's flashing color behavior to indicate they were hit. 

- flash_timer is reloaded to 30 every frame where a hit is recorded, and on frames where no hits are recorded it counts down to zero. 
- flash_count counts up to 11 while a hit was recorded before resetting and setting flash_phase to high. 
- flash_phase chooses the color during the flashing effect so that when set 1 = red and 0 = normal to flash between colors. 

*/
always_ff @(posedge frame_clk or posedge Reset) begin
    if (Reset) begin
        flash_timer <= 4'd0;
        flash_count <= 4'd0;
        flash_phase <= 1'b0;
    end
    else begin
        // Contact reloads the timer and lowers hp; otherwise count down.
        if (player_hit)
            flash_timer <= 5'd30;
        else if (flash_timer != 4'd0)
            flash_timer <= flash_timer - 4'd1;

       
        if (player_hit || (flash_timer != 4'd0)) begin
            if (flash_count == 4'd11) begin
                flash_count <= 4'd0;
                flash_phase <= ~flash_phase;
            end
            else begin
                flash_count <= flash_count + 4'd1;
            end
        end
        else begin
            flash_count <= 4'd0;
            flash_phase <= 1'b0;
        end
    end
end  

//Handle updating player health by resetting the base health to 92. If any frame reports contact with an attack we subtract by 1 hp. 
// A short cool down is introduced as well. Each point lost removes one of the yellow columns in the health bar. 

always_ff @(posedge frame_clk or posedge Reset) begin
if (Reset) begin
    player_hp  <= 7'd92;
    player_hit_coolDown <= 0; 
    game_over <= 1'b0; 
end
else if (player_hit && player_hp>0 && player_hit_coolDown==0) begin
    player_hp <= player_hp -1; 
    player_hit_coolDown <= 1'b1;
end
else if(player_hit && player_hp>0 && player_hit_coolDown ==1) begin
    player_hit_coolDown <= 1'b0; 
end
else if(player_hp ==0)begin 
game_over <= 1'b1; 
end
else begin
    player_hit_coolDown <= 1'b0; 
end

end


always_ff @(posedge frame_clk or posedge Reset) begin
    if (Reset)
        attack1_frames <= 10'd0;
    else if (attack_started && !stop_bone_recycle)
        attack1_frames <= attack1_frames + 10'd1;
end

/*
This includes the timing sequenece of the first attack 
attack1_frames begins at zero and increases once per frame while attack_start is asserted.

*/
always_ff @(posedge frame_clk or posedge Reset) begin
    if (Reset) begin
        minion_fly_timer <= 7'd0;
        beam_volley <= 2'd0;
        request_expansion <= 1'b0; 
    
    end
    else if (heads_visible) begin
        if (minion_fly_timer == beam_end_frame - 7'd1) begin
            minion_fly_timer <= 7'd0;
            beam_volley <= beam_volley + 2'd1;
            if(beam_volley == 2'd2)begin
            request_expansion <= 1'b1; 
            end
        end
        else if ((minion_fly_timer < 7'd24) || (BoneX >= 10'd567)) begin
            minion_fly_timer <= minion_fly_timer + 7'd1;
        end
    end
end


//Attack3 Bone cross jump instances. 
Bone_Cross_Jump from_left1 (
.frame_clk(frame_clk),
.Reset(Reset), 
.start(start), 
.from_left(1'b1),
.top_ena(1'b1), .bottom_ena(1'b1), .top_blue(1'b0), .bottom_blue(1'b0),
.speed(4'd4),
.top_y(10'd348), .bottom_y(10'd375),
.busy(busy_left1), .done(done_left1), .top_on(top_on_left1), .bottom_on(bottom_on_left1), .top_blue_on(top_blue_on_left1), .bottom_blue_on(bottom_blue_on_left1),
.bone_x(bone_x_left1), .top_y_on(top_y_on_left1), .bottom_y_on(bottom_y_on_left1)
);


Bone_Cross_Jump from_right1 (
.frame_clk(frame_clk),
.Reset(Reset), 
.start(start), 
.from_left(1'b0),
.top_ena(1'b1), .bottom_ena(1'b1), .top_blue(1'b0), .bottom_blue(1'b0),
.speed(4'd4),
.top_y(10'd348), .bottom_y(10'd375),
.busy(busy_right1), .done(done_right1), .top_on(top_on_right1), .bottom_on(bottom_on_right1), .top_blue_on(top_blue_on_right1), .bottom_blue_on(bottom_blue_on_right1),
.bone_x(bone_x_right1), .top_y_on(top_y_on_right1), .bottom_y_on(bottom_y_on_right1)
);

Bone_Cross_Jump from_left2 (
.frame_clk(frame_clk),
.Reset(Reset),
.start(start2),
.from_left(1'b1),
.top_ena(1'b1), .bottom_ena(1'b1), .top_blue(1'b0), .bottom_blue(1'b0),
.speed(4'd4),
.top_y(10'd348), .bottom_y(10'd375),
.busy(busy_left2), .done(),
.top_on(top_on_left2), .bottom_on(bottom_on_left2),
.top_blue_on(), .bottom_blue_on(),
.bone_x(bone_x_left2), .top_y_on(top_y_on_left2), .bottom_y_on(bottom_y_on_left2)
);

Bone_Cross_Jump from_right2 (
.frame_clk(frame_clk),
.Reset(Reset),
.start(start2),
.from_left(1'b0),
.top_ena(1'b1), .bottom_ena(1'b1), .top_blue(1'b0), .bottom_blue(1'b0),
.speed(4'd4),
.top_y(10'd348), .bottom_y(10'd375),
.busy(busy_right2), .done(),
.top_on(top_on_right2), .bottom_on(bottom_on_right2),
.top_blue_on(), .bottom_blue_on(),
.bone_x(bone_x_right2), .top_y_on(top_y_on_right2), .bottom_y_on(bottom_y_on_right2)
);

always_ff @(posedge frame_clk or posedge Reset) begin
    if(Reset) begin
    jump_count <= 4'd0;
    jump_wait <= 6'd0;
    attack3_done <= 1'b0;
    end
    else if (attack3_active) begin
        if (start || start2) begin
            jump_count <= jump_count + 4'd1;
            jump_wait <= 6'd43;
        end
        else if (jump_wait!= 6'd0) begin
            jump_wait <= jump_wait - 6'd1;
        end

        //End the attack after the eighth pair has left the arena.
        if (jump_count == 4'd8 && !busy_left1 && !busy_right1 &&!busy_left2 && !busy_right2)
            attack3_done <= 1'b1;
        end
end


// Attack3 collision detection (AI Assisted)
always_comb begin : jump_bone_proc
    logic col_busy, top_ena, bottom_ena, seg_ena;
    int col_x, top_y, bottom_y;
    int arena_l, arena_r, arena_t;
    int bone_l, bone_r, bone_t, bone_b;
    int closest_x, closest_y, dx, dy;

    jump_bone_on = 1'b0;
    jump_bone_hit = 1'b0;

    arena_l = 242 - int'(arena_expand_offset);
    arena_r = 398 + int'(arena_expand_offset);
    arena_t = 230 + int'(arena_top_offset);

    for (int i = 0; i < 4; i = i + 1) begin
        if (i == 0) begin
        col_busy = busy_left1;
        col_x = int'(bone_x_left1);
        top_ena = top_on_left1;
        bottom_ena = bottom_on_left1;
        top_y = int'(top_y_on_left1);
        bottom_y = int'(bottom_y_on_left1);
        end
        else if(i==1)begin
        col_busy = busy_right1;
        col_x = int'(bone_x_right1);
        top_ena = top_on_right1;
        bottom_ena = bottom_on_right1;
        top_y = int'(top_y_on_right1);
        bottom_y = int'(bottom_y_on_right1);
        end
        else if (i == 2) begin
        col_busy = busy_left2;
        col_x = int'(bone_x_left2);
        top_ena = top_on_left2;
        bottom_ena = bottom_on_left2;
        top_y = int'(top_y_on_left2);
        bottom_y = int'(bottom_y_on_left2);
        end
        else begin
        col_busy = busy_right2;
        col_x = int'(bone_x_right2);
        top_ena = top_on_right2;
        bottom_ena = bottom_on_right2;
        top_y = int'(top_y_on_right2);
        bottom_y = int'(bottom_y_on_right2);
        end

        //Make the bone 9 pixels wide and clip it to the arena.
        bone_l = col_x - 4;
        bone_r = col_x + 4;
        if (bone_l < arena_l)
            bone_l = arena_l;
        if (bone_r > arena_r)
            bone_r = arena_r;

        //Top and bottom bones share the same X position.
        closest_x = int'(BallX);
        if (closest_x < bone_l)
            closest_x = bone_l;
        else if (closest_x > bone_r)
            closest_x = bone_r;
        dx = int'(BallX) - closest_x;

        for (int j = 0; j < 2; j = j + 1) begin
            if (j == 0) begin
                seg_ena = top_ena;
                bone_t = arena_t;
                bone_b = top_y;
            end
            else begin
                seg_ena = bottom_ena;
                bone_t = bottom_y;
                bone_b = 386;
            end

            if (bone_t < arena_t)
                bone_t = arena_t;
            if (bone_b > 386)
                bone_b = 386;

            closest_y = int'(BallY);
            if (closest_y < bone_t)
                closest_y = bone_t;
            else if (closest_y > bone_b)
                closest_y = bone_b;
            dy = int'(BallY) - closest_y;

            if (col_busy && seg_ena && bone_l <= bone_r && bone_t <= bone_b) begin
                if ((int'(DrawX)>=bone_l && int'(DrawX)<=bone_r) && (int'(DrawY)>=bone_t && int'(DrawY)<=bone_b)) begin
                if (((int'(DrawX)>=col_x - 3 && int'(DrawX)<=col_x + 3) || (j == 0 && int'(DrawY)>=top_y - 2) || (j == 1 && int'(DrawY)<=bottom_y + 2)) &&
                ((j == 0 && int'(DrawY)!=top_y) || (j == 1 && int'(DrawY)!=bottom_y) || (int'(DrawX)>=col_x - 3 && int'(DrawX)<=col_x - 2) || (int'(DrawX)>=col_x + 2 && int'(DrawX)<=col_x + 3)))
                jump_bone_on = 1'b1;
                end
            
            //Same circular hitbox for a ball with a radius of 6 pixels.
            case (dx)
            0:
        if (dy >= -6 && dy <= 6)
            jump_bone_hit = 1'b1;
            -3, -2, -1, 1, 2, 3:
        if (dy >= -5 && dy <= 5)
            jump_bone_hit = 1'b1;
            -4, 4:
        if (dy >= -4 && dy <= 4)
            jump_bone_hit = 1'b1;
            -5, 5:
        if (dy >= -3 && dy <= 3)
            jump_bone_hit = 1'b1;
            -6, 6:
        if (dy == 0)
            jump_bone_hit = 1'b1;
        default: begin end
endcase
                
                    
            end
        end
    end
end









  
 // Current Drawing priority (from left to right): Arena, player, bone-wave attack1, health bar, black background   
    always_comb
    begin:RGB_Display                
         
         
     if(game_over ==1 )begin    
         Red = 4'h0;
         Green = 4'h0;
         Blue = 4'h0;
     end

    else if (head_on)begin     
    Red = 4'hf;
    Green = 4'hf;
    Blue = 4'hf;
    end      

    else if ((bone_on==1'b1)||(jump_bone_on==1'b1)) begin 
            Red = 4'hf;
            Green = 4'hf;
            Blue = 4'hf;
    end

        else if(health_on) begin
        Red = 4'hf;
        Blue  = 4'h0;

        if(health_fill)begin 
        Green = 4'hf; 
        end

        else begin
        Green = 4'h0; 
        end
    end 


    else if (arena_on) begin           
        Red = 4'hf;
        Green = 4'hf;
        Blue = 4'hf;
        end 
 
    else if (ball_on == 1'b1 && !attack3_resizing) begin
    if ((player_hit || (flash_timer != 4'd0)) && flash_phase) begin
        Red = 4'hf;
        Green = 4'h0;
        Blue = 4'h0;
    end
    
    else begin
        Red = 4'h0;
        Green = 4'h2;
        Blue = 4'hb;
        end
    end 

    else if (slam_warning_on) begin
        Red = 4'hf;
        Green = 4'h0;
        Blue = 4'h0;
    end

    else if (slam_tooth_on) begin
        Red = 4'hf;
        Green = 4'hf;
        Blue = 4'hf;
    end

    else if(beam_on)begin
    Red = 4'hf;
    Green = 4'hf;
    Blue  = 4'hf;
    end

 else begin 
            Red = 4'h0; 
            Green = 4'h0;
            Blue = 4'h0;
        end




               
    end
endmodule
