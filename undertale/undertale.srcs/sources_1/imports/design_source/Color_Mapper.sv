//    Color_Mapper.sv                                                    
//    Stephen Kempf                                                      
//    3-1-06                                                             
                                                                  
//    Modified by David Kesler      07-16-2008                           
//    Translated by Joe Meng        07-07-2013                               
//    Modified by Zuofu Cheng       08-19-2023                               
//    Modified by Andres Murdock    12-5-2026




/*
Color mapper is the center of this project because it handles rendering as well as fight logic. 
ball.sv supplies the player position, bone.sv supplies the position of the bone wave, and wall_slam.sv 
supplies the slam state and direction.

The mapper handles drawing shapes, calculating collision detection, HP tracking, and attack transitions 

It outputs the RGB color for the current pixel its checking, game logic signals, arena offsets, and attack flags. 
*/ 

module  color_mapper ( input  logic [9:0] BallX, BallY, DrawX, DrawY, Ball_size, BoneX,
                       input  logic attack_started, wave_filled, frame_clk, Reset, 
                       input logic [1:0] slam_direction,
                       input logic slam_warning, slam_spikes,
                       output logic [5:0] arena_expand_offset, arena_top_offset,
                       output logic [3:0]  Red, Green, Blue, 
                       output logic attack3_resizing, attack3_active, 
                       output logic stop_bone_recycle);

    //AI GENERATED .mem file and command!
    //-------------------------------------------------------------
    logic [127:0] sprite_rom [0:895];
    initial $readmemb("custom_sprite_rom_diagonal.mem", sprite_rom, 0, 895);
    //-------------------------------------------------------------

    // Drawing flags
    logic ball_on, arena_on, bone_on, health_on, health_fill, attack1_active, head_on; 
    
    // Player hit signals
	logic player_hit, flash_color; 
	logic [4:0] flash_timer;
	logic [3:0] flash_count; 
	logic [6:0] player_hp; 
	logic player_hit_coolDown; 
  
    // How long bone wave recycles for 
    logic [9:0] attack1_frames; 
    
    // Attack2 head and beam signals
    logic [6:0] minion_fly_timer;
    logic [9:0] left_head_X, right_head_X, top_head_Y, bottom_head_Y; 
    logic heads_visible; 
    logic [4:0] travel_frames;
    logic [5:0] offset;
    logic beam_on, beam_active; 
    logic beam_hit, bone_hit;

    //Wall slam signals and settings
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

   
   //Arena resize signals and flag assignment.  
    logic [5:0] target_expand_offset; // What the final target offset is.
    logic request_expansion; 
    logic [1:0] resize_counter;  //Used to space out the animation
    assign attack3_resizing = request_expansion && (arena_expand_offset!=target_expand_offset);
    

    //Attack3 module instance signals
    logic start, start2, jump_bone_on, jump_bone_hit;
    logic launch_pair, attack3_done;
    assign attack3_active = request_expansion && (arena_expand_offset==target_expand_offset) && !attack3_done;
    logic [3:0] jump_count;
    logic [5:0] jump_wait;

    // First left moving column
    logic busy_left1, done_left1, top_on_left1, bottom_on_left1, top_blue_on_left1, bottom_blue_on_left1;
    logic [9:0] bone_x_left1, top_y_left1, bottom_y_left1; 

    // First right moving column
    logic busy_right1, done_right1, top_on_right1, bottom_on_right1, top_blue_on_right1, bottom_blue_on_right1;
    logic [9:0] bone_x_right1, top_y_right1, bottom_y_right1; 

    // second left moving column
    logic busy_left2, top_on_left2, bottom_on_left2;
    logic [9:0] bone_x_left2, top_y_left2, bottom_y_left2;

    // second right moving column
    logic busy_right2, top_on_right2, bottom_on_right2;
    logic [9:0] bone_x_right2, top_y_right2, bottom_y_right2;


    // Handles tracking how long the first attack should recycle and run for. 
    assign stop_bone_recycle = (attack1_frames >= 10'd300);
    assign attack1_active = attack_started && (BoneX < 10'd567);
    
    //Frame counter for attack1
    always_ff @(posedge frame_clk or posedge Reset) begin
    if(Reset) begin
    attack1_frames <= 10'd0;end
    else if(attack_started && !stop_bone_recycle) begin
    attack1_frames <= attack1_frames + 10'd1;
    end
    end

    //attack3 signals 
    logic [9:0] col_X1, col_X2, col_X3, col_X4; 
    logic [9:0] top_Y1, top_Y2, top_Y3, top_Y4; 
    logic [9:0] bot_Y1, bot_Y2, bot_Y3, bot_Y4; 
    logic enabled1, enabled2, enabled3, enabled4; 




    //Game win/loss screen stuff. 
    logic game_win, game_over; 
    assign game_win = (attack3_done && (player_hp>0)); 
    logic [10:0] font_addr; 
    logic [7:0] font_data; 
    logic [9:0] word_x, word_y;
    logic [1:0] letter_slot;
    logic [7:0] glyph;
    logic [2:0] font_col;
    logic [3:0] font_row;
    logic in_word, text_pixel_on;

    // victory specific sequeence. 
    logic [7:0] victory_text_counter;
    logic [8:0] victory_slide_offset;
    logic victory_text_done;
    logic [10:0] victory_draw_x;
    assign victory_draw_x = DrawX + victory_slide_offset;

    // Game over specific sequence. 
    logic [9:0] gover_counter; 
    logic gover_heart_done, gover_heart_crack_done, gover_explode_done; 
    logic gover_crack_pixel;

    /*
    These assignments are for the game over animation. The animation has three stages 
    Heart -> Cracked Heart -> Heart explodes. The bottom 3 assginments are flags to indicate the 
    ending of those animation stages. 

    Alternativly, gover_crack_pixel checks if its in one of the three columns down the center of the heart sprite. 
    */
    assign gover_crack_pixel = gover_heart_done && ((DrawX >= 10'd318 && DrawX <= 10'd320 && DrawY < 10'd232) || (DrawX >= 10'd320 && DrawX <= 10'd322 && DrawY >= 10'd232 && DrawY <= 10'd241) ||(DrawX >= 10'd319 && DrawX <= 10'd321 && DrawY >= 10'd242));
    assign gover_heart_done = (gover_counter >= 10'd20);
    assign gover_heart_crack_done = (gover_counter >= 10'd44);
    assign gover_explode_done = (gover_counter >= 10'd124);



    //3 exploded heart specks
    logic [9:0] speck1_x, speck2_x, speck3_x;
    logic [9:0] speck1_y, speck2_y, speck3_y;
    logic speck1_pixel, speck2_pixel, speck3_pixel;
    logic gover_burst_pixel;

    
    //Each heart speck on the screen is actually a 3x3 pixel square. These check if the current pixel is inside that square and then sets a flag that it should be drawn red.  
    assign speck1_pixel =(DrawX >= speck1_x && DrawX < speck1_x+10'd3) && (DrawY>=speck1_y && DrawY < speck1_y + 10'd3);
    assign speck2_pixel = (DrawX >= speck2_x && DrawX < speck2_x + 10'd3)&& (DrawY >= speck2_y && DrawY < speck2_y + 10'd3);
    assign speck3_pixel =(DrawX >= speck3_x && DrawX < speck3_x + 10'd3) && (DrawY >= speck3_y && DrawY < speck3_y + 10'd3);
    assign gover_burst_pixel = game_over && gover_heart_crack_done && !gover_explode_done&&(speck1_pixel||speck2_pixel||speck3_pixel);




 
    logic in_heart; 

    //sprite ROM accessing math signals. 

    // Idle Boss Sprite 
    logic in_idle; 
    logic [9:0] idle_x, idle_y; 
    logic [127:0] idle_row_bits;
    logic [1:0] idle_pixel_color;

    // First Lazer Beam Attack Head Sprites 
    logic in_left_head;
    logic [9:0] left_head_x , left_head_y; 
    logic [127:0] left_head_row_bits; 
    logic [1:0] left_head_pixel_color ; 
    
    
    logic [9:0] right_head_x, right_head_y;
    logic [127:0]right_head_row_bits; 
    logic [1:0]right_head_pixel_color ; 
    logic in_right_head ;

    logic  [9:0]down_head_x, down_head_y; 
    logic [127:0]down_head_row_bits; 
    logic [1:0]down_head_pixel_color; 
    logic in_down_head;

    logic  [9:0] up_head_x, up_head_y; 
    logic [127:0]up_head_row_bits; 
    logic [1:0]up_head_pixel_color; 
    logic in_up_head;

    //Diagonal Lazer Beam Attack Head Sprites
    logic UL_in_head;
    logic [9:0] UL_head_x, UL_head_y;
    logic [127:0] UL_head_row_bits;
    logic [1:0] UL_head_pixel_color;

    logic UR_in_head;
    logic [9:0] UR_head_x, UR_head_y;
    logic [127:0] UR_head_row_bits;
    logic [1:0] UR_head_pixel_color;

    logic LL_in_head;
    logic [9:0] LL_head_x, LL_head_y;
    logic [127:0] LL_head_row_bits;
    logic [1:0] LL_head_pixel_color;

    logic LR_in_head;
    logic [9:0] LR_head_x, LR_head_y;
    logic [127:0] LR_head_row_bits;
    logic [1:0] LR_head_pixel_color;

    //Taller Lazer Beam Attack Head Sprites
    logic TL_in_head;
    logic [9:0] TL_head_x, TL_head_y;
    logic [127:0] TL_head_row_bits;
    logic [1:0] TL_head_pixel_color;

    logic TR_in_head;
    logic [9:0] TR_head_x, TR_head_y;
    logic [127:0] TR_head_row_bits;
    logic [1:0] TR_head_pixel_color;


    //Speech Bubble made out of rectangles
    logic bubble_on;
    logic [4:0] dialogue_slot;
    assign bubble_on = game_win && !victory_text_done && ((DrawX >= 10'd382 && DrawX <= 10'd525 && DrawY >= 10'd110 && DrawY <= 10'd157) || (DrawX >= 10'd355 && DrawX <= 10'd381 && DrawY >= 10'd148 && DrawY <= 10'd151));


    // (AI Generated) flying head assignments for attack2 and collision detection for the laser beams:
    //--------------------------------------------------------------------------------------------------------------------------------------- 
    // Attack2 head and beam signal assignements
    assign travel_frames = (minion_fly_timer < 7'd24) ? minion_fly_timer[4:0] : 5'd24;
    assign offset = travel_frames;
    assign left_head_X = 10'd185 + offset;
    assign right_head_X = 10'd455 - offset;
    assign top_head_Y = 10'd173 + offset;
    assign bottom_head_Y = 10'd443 - offset;
    assign beam_fire_frame = (beam_volley == 2'd2)? 7'd56: 7'd32;
    assign beam_end_frame  = (beam_volley == 2'd2)? 7'd86: 7'd62;
    assign heads_visible = stop_bone_recycle && (BoneX >= 10'd426) && (beam_volley != 2'd3);


    assign first_head_on = ( 
    ((DrawX >= left_head_X - 10'd24) && (DrawX <= left_head_X + 10'd24) && (DrawY >= 10'd238) && (DrawY <= 10'd286)) ||
    ((DrawX >= right_head_X - 10'd24) && (DrawX <= right_head_X + 10'd24) && (DrawY >= 10'd330) && (DrawY <= 10'd378)) ||
    ((DrawX >= 10'd250) && (DrawX <= 10'd298) && (DrawY >= top_head_Y - 10'd24) && (DrawY <= top_head_Y + 10'd24)) ||
    ((DrawX >= 10'd342) && (DrawX <= 10'd390) && (DrawY >= bottom_head_Y - 10'd24) && (DrawY <= bottom_head_Y + 10'd24)));

    //Enable the first beam attack when bone wave is over (567+) and check if pixel is inside our beam ranges (49 pixels wide/tall)
    assign beam_active = heads_visible && (BoneX >= 10'd567) && (minion_fly_timer >= beam_fire_frame) && (minion_fly_timer < beam_end_frame);
    assign first_beam_on = (
    // Left head fires right
    ((DrawX >= 10'd233) && (DrawX <= 10'd639) && (DrawY >= 10'd238) && (DrawY <= 10'd286)) ||
    // Right head fires left
    ((DrawX <= 10'd407) && (DrawY >= 10'd330) && (DrawY <= 10'd378)) ||
    // Top head fires down
    ((DrawX >= 10'd250) && (DrawX <= 10'd298) && (DrawY >= 10'd221) && (DrawY <= 10'd479)) ||
    // Bottom head fires up
    ((DrawX >= 10'd342) && (DrawX <= 10'd390) && (DrawY <= 10'd395)));
    assign player_hit = bone_hit || beam_hit || slam_hit || jump_bone_hit;

   //  beam collision detection
   assign first_beam_hit = (
    ((int'(BallY) + int'(Ball_size) >= 238) && (int'(BallY) - int'(Ball_size) <= 286)) ||
    ((int'(BallY) + int'(Ball_size) >= 330) && (int'(BallY) - int'(Ball_size) <= 378)) ||
    ((int'(BallX) + int'(Ball_size) >= 250) && (int'(BallX) - int'(Ball_size) <= 298)) ||
    ((int'(BallX) + int'(Ball_size) >= 342) && (int'(BallX) - int'(Ball_size) <= 390))
);

//---------------------------------------------------------------------------------------------------------------------------------------




/*
This block manages the resizing of arena from a square to a rectangle during different attack phases. 
Attack Phases that require a rectangle arena can request an expansion, which will set the target offset to 40 pixels.
To animate the resizing, it updates the horizontal bounds by changing them gradually.

- arena_expand_offset measures how far we've currently expanded. 
- target_expand_offset is the final distance we want to expand to.
- resize_counter is used for timing the animation of the borders changing
*/

//Lower the ceiling by 3 pixels for every 2 pixels the sides move. 
assign arena_top_offset = arena_expand_offset+(arena_expand_offset / 2);

always_comb begin
target_expand_offset = 6'd0; 
if(request_expansion)begin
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

// While resizing, during every third frame, increase two pixels towards what the target shape dimensions are.  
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

// (AI Generated) Bone_shape function.   
//---------------------------------------------------------------------------------------------------------------------------------------
/* 
Most of the bones are just rectangles, but for graphics purposes I asked AI to create a function to alter the rectangle to look a little more like a bone for graphics purposes. 
that takes a column and the row of the rectangle tip edge as inputs and returns signal to tell the 
color mapper whether to draw that pixel or not. Thus giving the tip of the rectangle a bone-ish texture look. 


Note that the rectangles are 8 pixels wide.

Key Signals: 
- column: The current pixel's column/x position inside the 8 pixel wide rectangle
- tip_row: The row/y position near the tip of the rectangle. (0 = The very tip, 1 = one row below the very tip, etc) 
- bone_shape: The return value of the function which is a 1 bit flag to tell the mapper whether to draw this pixel or not. 

Case statement picks the current row and the comparisons choose which columns to fill. (This kind of just makes little like nubs or lobes at the tips)
*/ 
function logic bone_shape(
    input logic [2:0] column, 
    input logic [2:0] tip_row  
    );

case (tip_row)
3'd0:bone_shape = (column>=3'd1 && column<=3'd2)||(column>=3'd5 && column<=3'd6);
3'd1:bone_shape = (column>=3'd1 && column<=3'd6);
3'd2:bone_shape = (column>=3'd1 && column<=3'd6);
3'd3:bone_shape = (column>=3'd1 && column<=3'd6);
default: bone_shape = (column >= 3'd2 && column <= 3'd5);
endcase
endfunction
//---------------------------------------------------------------------------------------------------------------------------------------





// (AI Generated) Wall slam rendering and collision detection  
//--------------------------------------------------------------------------------------------------------------------------------------- 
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
//--------------------------------------------------------------------------------------------------------------------------------------- 




// (AI Generated) Attack2 Beam Patterns and collisions 
//--------------------------------------------------------------------------------------------------------------------------------------- 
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
            // Four heads approach the arena from all four corners.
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


assign beam_on  = beam_active && beam_pixel;
assign beam_hit = beam_active && beam_collision;
//--------------------------------------------------------------------------------------------------------------------------------------- 



// Assign the size of the player
int Size;                                                                                                    
assign Size = Ball_size;                                                                                                           
                                                                                                                                       



// Checks if the current pixel belongs to the arena border. The conditional just checks if the pixel is within the inner and outer portion of the arena edge. 
    always_comb
    begin:arena_on_proc
    if ((DrawX >= 238-arena_expand_offset && DrawX <= 402+arena_expand_offset) && (DrawY >= 226+arena_top_offset && DrawY <= 390) && (DrawX < 242-arena_expand_offset || DrawX > 398+arena_expand_offset || DrawY < 230+arena_top_offset || DrawY > 386))
    arena_on = 1'b1;
else
    arena_on = 1'b0;
     end 





/*Draws the player health bar under the arena by checking if the current pixel is inside the bar AND if the health bar is filled.

Health bar dimensions: 92 pixels wide and 10 pixels tall. 
X: [274,365]
Y: [402,411]
Each column of the health bar represents one health point. 

health_fill is 1 when the pixel is inside the bar and its column position is less than player_hp
*/
    always_comb
    begin: health_on_proc
    health_on = 1'b0; 
    if ((DrawX >= 274 && DrawX <= 365) && (DrawY >= 402 && DrawY <= 411))   
    health_on = 1'b1; 
    health_fill = health_on && ((DrawX - 10'd274) < player_hp);   
    end









/*
bone_on_proc handles drawing the bone wave in attack1 as well as collision detection. 
It creates eight bone pairs with an adjustable gap between them, and checks each pair for two things whether to draw the current pixel and whether the player got hit.


Each bone pair is 24 pixels apart. Originally, the logic for this attack was centered around one moving bone, 
but was altered to work for multiple bones with recycling since it fit the attack idea well.


*/    
int pair_x, gap_y;
int boneRight, boneLeft, distX, distY, closestX, closestY; //Signed variables for collision detection math. 


always_comb begin: bone_on_proc
    bone_on = 1'b0; 
    bone_hit = 1'b0; 
    pair_x = 0;
    gap_y = 308;
    boneRight =0; 
    boneLeft = 0; 
    distX = 0; 
    distY = 0; 
    closestX =0; 
    closestY = 0;   

// This loop creates the 8 bone pairs (i = {0-7}), and each one is spaced 24 pixels behind the prior iteration. 
for(int i = 0; i<8; i=i+1)begin 
    pair_x = int'(BoneX)-i*24;
        
// Any bone pair that is still moving rightward when the bone in front of it wraps back around, gets 192 added to it to keep its position. 
if(wave_filled && pair_x < 234) begin
pair_x = pair_x + 192;
end

    // Fixed gap of 44 pixels so just choose the height where it begins for each bone pair. 
    case(i)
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

    // Check the pixel is inside the arena, inside the pair's width, and above or below the gap. 
    if(attack1_active && (DrawX>=242 && DrawX<=398) && (DrawY>=230 && DrawY<=386) && (int'(DrawX)>=pair_x && int'(DrawX)<=pair_x+7) && ((int'(DrawY)<=gap_y-23) || (int'(DrawY)>=gap_y+22)))begin
        
        // AI(Generated)-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
        // Make it more "bone" shaped by narrowing the middle part of the rectangle (Pixels 1-6) and then at the tip don't draw some pixels to form tiny bumps. 
        if(((int'(DrawX)>=pair_x+1 && int'(DrawX)<=pair_x+6) || (int'(DrawY)>=gap_y-25 && int'(DrawY)<=gap_y-23)||(int'(DrawY)>=gap_y+22 && int'(DrawY)<=gap_y+24)) && ((int'(DrawY)!=gap_y-23 && int'(DrawY)!=gap_y+22) || (int'(DrawX)>=pair_x+1 && int'(DrawX)<=pair_x + 2) || (int'(DrawX)>=pair_x+5 && int'(DrawX)<=pair_x+6)))begin
        bone_on = 1'b1;
        end
        //-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

    end




// (AI Generated) Attack1 Collision Detection Calculations
//---------------------------------------------------------------------------------------------------------------------------------------        
    // Collision Detection Math, using circular hit box and clamping with temporary closest position updates.     
    if(attack1_active && (pair_x <= 398) && (pair_x + 7 >= 242)) begin

    // Clip the bone's horizontal edges to the arena.
    boneLeft = pair_x;
    if(boneLeft < 242)
        boneLeft = 242;

    boneRight = pair_x + 7;
    if(boneRight > 398)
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
//---------------------------------------------------------------------------------------------------------------------------------------        








/*
This uses the player_hit signal from the attacks to control the player's flashing color behavior to indicate they were hit. 

- flash_timer is reloaded to 30 every frame where a hit is recorded, and on frames where no hits are recorded it counts down to zero. 
- flash_count counts up to 11 while a hit was recorded before resetting and toggling flash_color. 
- flash_color chooses the color during the flashing effect so that when set 1 = red and 0 = normal to flash between colors. 

*/
always_ff @(posedge frame_clk or posedge Reset) begin
    if (Reset) begin
    flash_timer <= 4'd0;
    flash_count <= 4'd0;
    flash_color <= 1'b0;
    end
    else begin
        // Contact reloads the timer; otherwise count down.
        if (player_hit) begin
        flash_timer <= 5'd30;
        end 

        else if (flash_timer != 4'd0) begin
        flash_timer <= flash_timer - 4'd1;
        end
       
        if (player_hit || (flash_timer != 4'd0)) begin
            if (flash_count == 4'd11) begin
                flash_count <= 4'd0;
                flash_color <= ~flash_color;
            end
            else begin
            flash_count <= flash_count + 4'd1;
            end
        end

        else begin
        flash_count <= 4'd0;
        flash_color <= 1'b0;
    end
    end
end  




/*
This manages player health points as well as the cool down between taking damage so that the game is a little more forgiving. 
The player begins with 92 health points, when they are hit and they aren't on cool down reduce the HP by 1. 
When the HP hits zero then gameover. 
*/

always_ff @(posedge frame_clk or posedge Reset)begin
if(Reset) begin
player_hp  <= 7'd92;
player_hit_coolDown <= 0; 
game_over <= 1'b0; 
end


else if(player_hit && player_hp>0 && player_hit_coolDown==0)begin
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





/*
This manages the attack2 timing for the floating bone heads. 

Once the attack begins, minion_fly_timer starts counting and the first 24 frames are when the minions on screen fly into position. 
It waits until the first attack ends before continuing to the lazer beam volley firing sequence. 

When the lazer beam volley  finishes, the timer resets and the next heads fly in. After all of them finish, it requests an arena expansion before attack 3 begins. 

Key Signals: 
- beam_volley indicates what the current firing sequence is 0 = four straight beams, 1= diagonal beams, 2 = tall beams, and 3 = volley_finished. 
- heads_visible is a flag to say that attack1 is finishing and to begin moving the lazer beam heads on screen. 
- minion_fly_timer is a frame counter for attack2 and resets to zero after every beam volley. 
- beam_end_frame is the last frame before the next volley. 

*/
always_ff @(posedge frame_clk or posedge Reset) begin
    if(Reset) begin
    minion_fly_timer <= 7'd0;
    beam_volley <= 2'd0;
    request_expansion <= 1'b0; 
    end

    else if (heads_visible) begin
    if(minion_fly_timer == beam_end_frame-7'd1) begin
    minion_fly_timer<=7'd0;
    beam_volley <= beam_volley + 2'd1;

        if(beam_volley == 2'd2)begin
        request_expansion <= 1'b1; 
        end
        end

        else if ((minion_fly_timer<7'd24) || (BoneX>=10'd567)) begin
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
.bone_x(bone_x_left1), .top_y_on(top_y_left1), .bottom_y_on(bottom_y_left1)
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
.bone_x(bone_x_right1), .top_y_on(top_y_right1), .bottom_y_on(bottom_y_right1)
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
.bone_x(bone_x_left2), .top_y_on(top_y_left2), .bottom_y_on(bottom_y_left2)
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
.bone_x(bone_x_right2), .top_y_on(top_y_right2), .bottom_y_on(bottom_y_right2)
);


// (AI generated) Schedules the 4 bone bone_cross_jump instances above to create 8 total jumps. 
//--------------------------------------------------------------------------------------
assign launch_pair = attack3_active && (jump_count < 4'd8) && (jump_wait == 6'd0);
assign start = launch_pair && !jump_count[0] && !busy_left1 && !busy_right1;
assign start2 = launch_pair && jump_count[0] && !busy_left2 && !busy_right2;
// -------------------------------------------------------------------------------------

//This counts how many Attack3 obstacles have launched, spaces them, and checks when they leave the arena.
always_ff @(posedge frame_clk or posedge Reset) begin
    if(Reset) begin
    jump_count<=4'd0;
    jump_wait<=6'd0;
    attack3_done <= 1'b0;
    end
    
    //Begin the attack, update the jump count, reset the counter for waiting between launches to 43 frames. 
    else if(attack3_active) begin
    if(start || start2) begin
    jump_count <= jump_count + 4'd1;
    jump_wait <= 6'd43;
    end

    //Decrease the launch counter
    else if (jump_wait!= 6'd0) begin
     jump_wait <= jump_wait - 6'd1;
    end

    //End the attack after the eighth pair has left the arena
    if (jump_count == 4'd8 && !busy_left1 && !busy_right1 &&!busy_left2 && !busy_right2)
    attack3_done <= 1'b1;
    end
end






/*
jump_bone_proc handles the drawing logic for Attack3. Each instance of bone_cross_jump gives the posiiton of its moving column. 
Then use that position to check if the current pixel is inside the bone pair. 
*/

always_comb begin: jump_bone_proc
jump_bone_on = 1'b0; 

//Renamed the instance coordinate signals to make life easier.   
enabled1 = busy_left1; 
enabled2 = busy_right1;

enabled3 = busy_left2;
enabled4 = busy_right2;

col_X1 = bone_x_left1; 
col_X2 = bone_x_right1; 
col_X3 = bone_x_left2; 
col_X4 = bone_x_right2; 

top_Y1 = top_y_left1; 
top_Y2 = top_y_right1; 
top_Y3 = top_y_left2; 
top_Y4 = top_y_right2;

bot_Y1 = bottom_y_left1; 
bot_Y2 = bottom_y_right1; 
bot_Y3 = bottom_y_left2; 
bot_Y4 = bottom_y_right2;

//Check if the current pixel is inside the arena bounds & inside the current bone bounds. 
if((enabled1 && DrawX >= 10'd202 && DrawX <= 438 && DrawY >= 10'd290 && DrawY <= 10'd386) && 
(DrawX >= col_X1 - 4 && DrawX <= col_X1 + 3 ) && ((top_on_left1 && DrawY <= top_Y1 && DrawY >= 230 + arena_top_offset) || ( bottom_on_left1 && DrawY >= bot_Y1 && DrawY <= 10'd386 ))) begin
jump_bone_on = 1'd1;  
end


//Check if the current pixel is inside the arena bounds & inside the current bone bounds. 
if((enabled2 && DrawX >= 10'd202 && DrawX <= 438 && DrawY >= 10'd290 && DrawY <= 10'd386) && 
(DrawX >= col_X2 - 4 && DrawX <= col_X2 + 3 ) && ((top_on_right1 && DrawY <= top_Y2 && DrawY >= 230 + arena_top_offset) || ( bottom_on_right1 && DrawY >= bot_Y2 && DrawY <= 10'd386 ))) begin
jump_bone_on = 1'd1; 
end

//Check if the current pixel is inside the arena bounds & inside the current bone bounds. 
if((enabled3 && DrawX >= 10'd202 && DrawX <= 438 && DrawY >= 10'd290 && DrawY <= 10'd386) && 
(DrawX >= col_X3 - 4 && DrawX <= col_X3 + 3 ) && ((top_on_left2 && DrawY <= top_Y3 && DrawY >= 230 + arena_top_offset) || ( bottom_on_left2 && DrawY >= bot_Y3 && DrawY <= 10'd386 ))) begin
jump_bone_on = 1'd1; 
end


//Check if the current pixel is inside the arena bounds & inside the current bone bounds. 
if((enabled4 && DrawX >= 10'd202 && DrawX <= 438 && DrawY >= 10'd290 && DrawY <= 10'd386) && 
(DrawX >= col_X4 - 4 && DrawX <= col_X4 + 3 ) && ((top_on_right2 && DrawY <= top_Y4 && DrawY >= 230 + arena_top_offset) || ( bottom_on_right2 && DrawY >= bot_Y1 && DrawY <= 10'd386 ))) begin
jump_bone_on = 1'd1; 
end
end


// (AI-generated) collision detection for Attack3.
// ------------------------------------------------------------------------------------------
always_comb begin: jump_hit_proc
    logic ena, top_ena, bot_ena;
    logic [9:0] col_x, top_y, bot_y;
    logic [10:0] bone_l, bone_r, ceil_y, dx, reach_y, ball_bot;

    jump_bone_hit = 1'b0;

    ceil_y = 11'd230 + arena_top_offset;
    if(ceil_y < 11'd290)
        ceil_y = 11'd290;

    for(logic [2:0] i = 3'd0; i < 3'd4; i = i + 3'd1) begin
        case(i)
            3'd0: begin
                ena = enabled1;
                col_x = col_X1;
                top_y = top_Y1;
                bot_y = bot_Y1;
                top_ena = top_on_left1;
                bot_ena = bottom_on_left1;
            end
            3'd1: begin
                ena = enabled2;
                col_x = col_X2;
                top_y = top_Y2;
                bot_y = bot_Y2;
                top_ena = top_on_right1;
                bot_ena = bottom_on_right1;
            end
            3'd2: begin
                ena = enabled3;
                col_x = col_X3;
                top_y = top_Y3;
                bot_y = bot_Y3;
                top_ena = top_on_left2;
                bot_ena = bottom_on_left2;
            end
            default: begin
                ena = enabled4;
                col_x = col_X4;
                top_y = top_Y4;
                bot_y = bot_Y4;
                top_ena = top_on_right2;
                bot_ena = bottom_on_right2;
            end
        endcase

        // Clip the rectangle to the same X bounds used for drawing.
        bone_l = col_x - 11'd4;
        bone_r = col_x + 11'd3;
        if(bone_l < 11'd202)
            bone_l = 11'd202;
        if(bone_r > 11'd438)
            bone_r = 11'd438;

        dx = 11'd0;
        if(BallX < bone_l)
            dx = bone_l - BallX;
        else if(BallX > bone_r)
            dx = BallX - bone_r;

        // How far the radius-6 player reaches vertically at this X distance.
        case(dx)
            11'd0: reach_y = 11'd6;
            11'd1, 11'd2, 11'd3: reach_y = 11'd5;
            11'd4: reach_y = 11'd4;
            11'd5: reach_y = 11'd3;
            default: reach_y = 11'd0;
        endcase

        ball_bot = BallY + reach_y;

        if(ena && bone_l <= bone_r && dx <= 11'd6 &&
           ball_bot >= 11'd290 && BallY <= 11'd386 + reach_y) begin
            if(top_ena && top_y >= ceil_y && ball_bot >= ceil_y &&
               BallY <= top_y + reach_y)
                jump_bone_hit = 1'b1;

            if(bot_ena && bot_y <= 10'd386 && ball_bot >= bot_y)
                jump_bone_hit = 1'b1;
        end
    end
end
// ------------------------------------------------------------------------------------------------




//Font_ROM Instance. 
font_rom characters(
.addr(font_addr),
.data(font_data)
);


 
/*
(AI Assisted), while the code and calculation logic decisions are authored by me, AI supplied some glyph indexing and scaling formulas, 
including the row and column mapping for the 13×13 player heart to scale the glyph correctly. 


This block uses the Font_Rom form project 7 to draw "GAME OVER", BOSS speech buble dialogue, 
the HP label by the health bar, and the heart sprite since it was already inside the provided 
Lab 7 ROM. 

Each glyph is 16 rows by 8 pixels wide. The glyph code and row number pick one row from the ROM. 
The column selects a single bit from that row and RGB_Display picks the color for the current pixel using that bit. 

Key Signals: 
- word_x and word_y are the x,y coordinates of the current pixel inside the region we are actually displaying the word. 
- Letter_slot and dialogue_slot choose a specific letter inside the word. 
- glyph is the character code for the chosen letter.
- font_row and font_col choose a specific pixel inside the glyph after scaling it and choosing its position.
- font_addr chooses the row inside the font_rom and font_data is the bits from that row. 
- in_word and in_heart are flags to say that the current pixel is either inside the heart sprite or the text. 
- text_pixel_on and ball_on are flags to say if the chosen glyph bit is 1 or 0 for that sprite. 
*/

always_comb begin: Font_ROM_Lookup  
    in_word = 1'b0; 
    word_x = 1'b0;
    word_y = 1'b0;
    letter_slot = 1'b0;
    glyph = 1'b0;
    font_row = 1'b0;
    font_col = 1'b0;
    font_addr = 11'd0; 
    in_heart = 1'b0;
    dialogue_slot = 5'd0;

    //Once the game over animation ends, the word 'GAME' in big letters runs from X[192,447] and Y[80–159]. 
    if(game_over && gover_explode_done&& DrawX >= 192 && DrawX <= 447 && DrawY >= 80 && DrawY <=159) begin
    
        //Find the pixel's position inside the word and choose its 64 pixel wide letter position. 
        in_word = 1'b1; 
        word_x = DrawX - 10'd192;
        word_y = DrawY - 10'd80;
        letter_slot = word_x /64; 
 
        //Lookup the corresponding character code for this letter inside the FONT ROM based on which letter of 'GAME' it is. 
        case(letter_slot) 
        2'd0: glyph = 8'h47; 
        2'd1: glyph = 8'h41; 
        2'd2: glyph = 8'h4D;  
        2'd3: glyph = 8'h45; 
        default: glyph = 8'h47; 
        endcase   

        //get the corresponding font ROM row address, then the data, then the column in that row. 
        font_col = (word_x % 64)/8; 
        font_row = (word_y / 8) + 2; 
        font_addr = glyph*16 + font_row; 
    end


    //Same thing but for 'OVER'
    else if(game_over && gover_explode_done && DrawX >= 192 && DrawX <= 447 && DrawY >= 176 && DrawY <=255) begin
        in_word = 1'b1;
        word_x = DrawX - 10'd192;
        word_y = DrawY - 10'd176;
        letter_slot = word_x /64;

        case(letter_slot)
        2'd0: glyph = 8'h4F;
        2'd1: glyph = 8'h56;
        2'd2: glyph = 8'h45;
        2'd3: glyph = 8'h52;
        default: glyph = 8'h4F;
        endcase

        font_col = (word_x % 64)/8;
        font_row = (word_y / 8) + 2;
        font_addr = glyph*16 + font_row;

    end 



//Same thing but for the boss dialogue on the win screen which is at a smaller scale but with more characters
else if (game_win && !victory_text_done && DrawX >= 10'd390 && DrawX <= 10'd517 && DrawY >= 10'd118 && DrawY <= 10'd149) begin
    in_word = 1'b1;
    word_x = DrawX - 10'd390;
    word_y = DrawY - 10'd118;
    dialogue_slot = word_x / 10'd8;
    if (word_y >= 10'd16)
    dialogue_slot = dialogue_slot + 5'd16;

    case (dialogue_slot)
    5'd0: glyph = 8'h68; 
    5'd2: glyph = 8'h68; 
    5'd12: glyph = 8'h68; 

    5'd1: glyph = 8'h75; 
    5'd6: glyph = 8'h75; 


     5'd3:  glyph = 8'h2E;
     5'd31: glyph = 8'h2E;

    5'd5:  glyph = 8'h67; 

    5'd7:  glyph = 8'h65; 
       
    5'd8: glyph = 8'h73; 
    5'd9: glyph = 8'h73; 
    5'd14: glyph = 8'h73; 
    5'd17: glyph = 8'h73; 
    5'd24: glyph = 8'h73; 
    5'd27: glyph = 8'h73; 

    5'd11:glyph = 8'h74;
    5'd25: glyph = 8'h74;
    5'd28: glyph = 8'h74; 

    5'd13: glyph = 8'h69; 
    5'd16: glyph = 8'h69; 

    5'd19: glyph = 8'h6D; 
    5'd20: glyph = 8'h79; 
    5'd22: glyph = 8'h6C; 
    5'd23: glyph = 8'h61; 
    5'd29: glyph = 8'h6F; 
    5'd30: glyph = 8'h70; 
    default: glyph = 8'h20;
    endcase
    font_col = word_x % 10'd8;
    font_row = word_y % 10'd16;
    font_addr = {glyph[6:0], font_row};
end




    //Same thing but for 'HP' next to the health bar
    else if(!game_over && !game_win && DrawX >= 252 && DrawX <= 267 && DrawY >= 403 && DrawY <=410) begin
        in_word = 1'b1;
        word_x = DrawX - 10'd252;
        word_y = DrawY - 10'd403;
        letter_slot = word_x /8;

        case(letter_slot)
        2'd0: glyph = 8'h48;
        2'd1: glyph = 8'h50;
        default: glyph = 8'h48;
        endcase

        font_col = word_x % 8;
        font_row = word_y + 2;
        font_addr = glyph*16 + font_row;
    end       
    

    //During the death animation fetch the heart sprite from font ROM and place it in the middle of the screen. 
    else if (game_over && !gover_heart_crack_done && DrawX >= 10'd306 && DrawX <= 10'd337 && DrawY >= 10'd208 && DrawY <= 10'd271) begin
    in_heart = 1'b1;
    glyph = 8'h03;
    font_col = (DrawX - 10'd306) / 10'd4;
    font_row = (DrawY - 10'd208) / 10'd4;
    font_addr = {glyph[6:0], font_row};
end
       


// Implementing a heart sprite on a radius = 6 ball. SO define the heart region to be 13x13, then do a font ROM lookup. 
    else if(!game_over && DrawX >= BallX - 10'd6 && DrawX <= BallX + 10'd6 &&DrawY >= BallY - 10'd6 && DrawY <= BallY +10'd6) begin
        in_heart = 1'b1;
        word_x = DrawX - (BallX - 10'd6);
        word_y = DrawY - (BallY - 10'd6);
        glyph = 8'h03;    
        font_col = word_x /2;

        // The original sprite needs to be stretched a little to fit into a 13x13 box so these if statements handle that. 
        if(word_x >= 7)begin
        font_col = (word_x + 1)/2;
        end
        
        if(word_y < 2)begin
        font_row = 4'd4;
        end

        else if(word_y < 7)begin
        font_row = 4'd5;
        end

        else begin
        font_row = 9 + (word_y - 7)/2;
        end
    font_addr = glyph*16 + font_row;
    end 
text_pixel_on = in_word && font_data[7 - font_col];
ball_on = in_heart && font_data[7 - font_col];
end





//Handle timing of the victory animation events. 
always_ff @(posedge frame_clk or posedge Reset) begin
    if(Reset) begin
    victory_text_counter <= 8'd0;
    victory_text_done <= 1'b0;
    victory_slide_offset <= 9'd0;
    end

    else if(game_win) begin

    if(!victory_text_done) begin
    if(victory_text_counter == 8'd179)
    victory_text_done <= 1'b1;
        
        else begin
        victory_text_counter <= victory_text_counter + 8'd1;
        end
        end

        else if (victory_slide_offset < 9'd396)
        victory_slide_offset <= victory_slide_offset + 9'd4;
        end
    end





//Handle timing of the game over animation events + update the step change of each pixel's X and Y coordinates. 
always_ff @(posedge frame_clk or posedge Reset) begin
    if(Reset)begin
    gover_counter <= 10'd0; 
    speck1_x <= 10'd320;
    speck1_y <= 10'd238;

    speck2_x <= 10'd320;
    speck2_y <= 10'd240;

    speck3_x <= 10'd320;
    speck3_y <= 10'd242; 
    end
    
   else if(game_over && gover_counter < 10'd124) begin
    gover_counter <= gover_counter + 10'd1;

// Manually set the step sizes of the exploded heart specks
    if(gover_heart_crack_done) begin
    speck1_x <= speck1_x-10'd3;
    speck2_x <= speck2_x + 10'd2;
    speck3_x <= speck3_x + 10'd1;

    if(gover_counter>=10'd52) begin
    speck1_y <= speck1_y + 10'd4;
    speck2_y <= speck2_y + 10'd5;
    speck3_y <= speck3_y + 10'd4;
    end
end
    end
    

    end    








/*
I used AI to generate the the undertale sprites bitmap in a .mem file as well as to get the accessing/scaling formulas such as [127-2*idle_x-:2]. 
This file is loaded at the top of colormapper.sv

This block checks whether the current pixel is currently inside either Sans BOSS sprite or one of the floating heads during attack2. 
Each sprite is 64 x 64 pixels but each pixel takes two bits to store its color, so one row is actually 128 bits wide

Similar to the font ROM, use idle_y to read a single row of the sprite while idle_x gets the two stored color bits for each pixel. 

Key Signals: 
- in_idle says whether the current pixel is even part of the sans sprite. 
- idle_x and idle_y are the current column and row of the stored sprite.
- idle_row_bits holds the entire 128 bits of 1 row of the sprite. 
- idle_pixel_color are the two bits corresponding to the color of that pixel inside the ROM. 

*/

always_comb begin: IDLE_SRITE_LOOKUP

    idle_x = 10'd0; 
    idle_y = 10'd0; 
    idle_row_bits =127'd0; 
    idle_pixel_color =2'd0; 
    in_idle = 1'b0;

    //Check if inside the idle sprite position. 
    if(!game_over && victory_draw_x >= 268 && victory_draw_x <= 395 && DrawY >= 94 && DrawY <=221) begin
    in_idle = 1'b1;
    idle_x = (victory_draw_x - 10'd268) / 10'd2;
    idle_y = (DrawY - 10'd94) / 10'd2; 


    if(game_win)
    idle_row_bits = sprite_rom[10'd64 + idle_y];
    else
    idle_row_bits = sprite_rom[idle_y];
    idle_pixel_color = idle_row_bits[127-2*idle_x-:2];

end
    end









/*
Same idea for row and column lookup inside the sprite ROM, this time for the lazer beam heads though. 

beam_volley indicates which of the three lazer beam sequences the program is currently in so that we can lookup the corresponding heads. 
Each head already was implemented as a square with its own boundaries so I reused those when positioning the sprite. Each head also has its own
sprite inside the ROM. The final beam volley is twice the normal size vertically so to stretch them out I just copied each sprite row twice. 

head_on goes high if the pixel is inside any of the sprite heads and the defined color in the ROM is white. 


Key signals: 

Each head gets its own coordinates, its own row data, and its own color. 

There are a total of 10 head. 


*/

always_comb begin: HEAD_SPRITE_LOOKUP
//Defaults... (it got a little long)
left_head_x = 10'd0; 
left_head_y = 10'd0; 
left_head_row_bits =127'd0; 
left_head_pixel_color =2'd0; 
in_left_head = 1'b0;
right_head_x = 10'd0; 
right_head_y = 10'd0; 
right_head_row_bits =127'd0; 
right_head_pixel_color =2'd0; 
in_right_head = 1'b0;
down_head_x = 10'd0; 
down_head_y = 10'd0; 
down_head_row_bits =127'd0; 
down_head_pixel_color =2'd0; 
in_down_head = 1'b0;
up_head_x = 10'd0; 
up_head_y = 10'd0; 
up_head_row_bits =127'd0; 
up_head_pixel_color =2'd0; 
in_up_head = 1'b0;
UL_head_x = 10'd0;
UL_head_y = 10'd0;
UL_head_row_bits = 128'd0;
UL_head_pixel_color = 2'd0;
UL_in_head = 1'b0;
UR_head_x = 10'd0;
UR_head_y = 10'd0;
UR_head_row_bits = 128'd0;
UR_head_pixel_color = 2'd0;
UR_in_head = 1'b0;
LL_head_x = 10'd0;
LL_head_y = 10'd0;
LL_head_row_bits = 128'd0;
LL_head_pixel_color = 2'd0;
LL_in_head = 1'b0;
LR_head_x = 10'd0;
LR_head_y = 10'd0;
LR_head_row_bits = 128'd0;
LR_head_pixel_color = 2'd0;
LR_in_head = 1'b0;
TL_head_x = 10'd0;
TL_head_y = 10'd0;
TL_head_row_bits = 128'd0;
TL_head_pixel_color = 2'd0;
TL_in_head = 1'b0;
TR_head_x = 10'd0;
TR_head_y = 10'd0;
TR_head_row_bits = 128'd0;
TR_head_pixel_color = 2'd0;
TR_in_head = 1'b0;

    //left head 
    if(!game_over && heads_visible && beam_volley == 2'd0 && DrawX >= left_head_X - 10'd32 && DrawX <=left_head_X + 10'd31 &&DrawY >= 10'd230 && DrawY <= 10'd293)begin
    in_left_head= 1'b1;
    left_head_x = DrawX - (left_head_X - 10'd32);
    left_head_y = DrawY - 10'd230;
    left_head_row_bits = sprite_rom[10'd576 + left_head_y];
    left_head_pixel_color = left_head_row_bits[127 - 2*left_head_x-:2];
    end

    //right head 
    if(!game_over && heads_visible && beam_volley == 2'd0 && DrawX >= right_head_X - 10'd32 && DrawX <= right_head_X + 10'd31 &&DrawY >= 10'd322 && DrawY <= 10'd385)begin
    in_right_head = 1'b1;
    right_head_x = DrawX - (right_head_X - 10'd32);
    right_head_y = DrawY - 10'd322;
    right_head_row_bits = sprite_rom[10'd448 + right_head_y];
    right_head_pixel_color = right_head_row_bits[127 - 2*right_head_x -: 2];
    end

    //down head 
     if(!game_over && heads_visible && beam_volley == 2'd0 &&DrawX >= 10'd242 && DrawX <= 10'd305 && DrawY >= top_head_Y - 10'd32 && DrawY <= top_head_Y + 10'd31)begin
    in_down_head = 1'b1;
    down_head_x = DrawX - 10'd242;
    down_head_y = DrawY - (top_head_Y - 10'd32);
    down_head_row_bits = sprite_rom[10'd384 + down_head_y];
    down_head_pixel_color = down_head_row_bits[127 - 2*down_head_x -: 2];
    end

    //up head 
    if(!game_over && heads_visible && beam_volley == 2'd0 &&DrawX >= 10'd334 && DrawX <= 10'd397 &&DrawY >= bottom_head_Y - 10'd32 && DrawY <= bottom_head_Y + 10'd31)begin
    in_up_head = 1'b1;
    up_head_x = DrawX - 10'd334;
    up_head_y = DrawY - (bottom_head_Y - 10'd32);
    up_head_row_bits = sprite_rom[10'd512 + up_head_y];
    up_head_pixel_color = up_head_row_bits[127 - 2*up_head_x -: 2];
    end

    //upper left diag head. 
    if(!game_over && heads_visible && beam_volley == 2'd1 && DrawX >= left_head_X - 10'd32 && DrawX <= left_head_X + 10'd31 && DrawY >= top_head_Y - 10'd32 && DrawY <= top_head_Y + 10'd31)begin
    UL_in_head = 1'b1;
    UL_head_x = DrawX - (left_head_X - 10'd32);
    UL_head_y = DrawY - (top_head_Y - 10'd32);
    UL_head_row_bits = sprite_rom[10'd640 + UL_head_y];
    UL_head_pixel_color = UL_head_row_bits[127 - 2*UL_head_x -: 2];
    end

    //upper right diag head. 
    if(!game_over && heads_visible && beam_volley == 2'd1 && DrawX >= right_head_X - 10'd32 && DrawX <= right_head_X + 10'd31 && DrawY >= top_head_Y - 10'd32 && DrawY <= top_head_Y + 10'd31)begin
    UR_in_head = 1'b1;
    UR_head_x = DrawX - (right_head_X - 10'd32);
    UR_head_y = DrawY - (top_head_Y - 10'd32);
    UR_head_row_bits = sprite_rom[10'd704 + UR_head_y];
    UR_head_pixel_color = UR_head_row_bits[127 - 2*UR_head_x -: 2];
    end

    //lower left diag head. 
    if(!game_over && heads_visible && beam_volley == 2'd1 && DrawX >= left_head_X - 10'd32 && DrawX <= left_head_X + 10'd31 && DrawY >= bottom_head_Y - 10'd32 && DrawY <= bottom_head_Y + 10'd31)begin
    LL_in_head = 1'b1;
    LL_head_x = DrawX - (left_head_X - 10'd32);
    LL_head_y = DrawY - (bottom_head_Y - 10'd32);
    LL_head_row_bits = sprite_rom[10'd768 + LL_head_y];
    LL_head_pixel_color = LL_head_row_bits[127 - 2*LL_head_x -: 2];
    end

    //lower right diag head. 
    if(!game_over && heads_visible && beam_volley == 2'd1 && DrawX >= right_head_X - 10'd32 && DrawX <= right_head_X + 10'd31 && DrawY >= bottom_head_Y - 10'd32 && DrawY <= bottom_head_Y + 10'd31)begin
    LR_in_head = 1'b1;
    LR_head_x = DrawX - (right_head_X - 10'd32);
    LR_head_y = DrawY - (bottom_head_Y - 10'd32);
    LR_head_row_bits = sprite_rom[10'd832 + LR_head_y];
    LR_head_pixel_color = LR_head_row_bits[127 - 2*LR_head_x -: 2];
    end

    //tall left head. 
    if(!game_over && heads_visible && beam_volley == 2'd2 && DrawX >= left_head_X - 10'd32 && DrawX <= left_head_X + 10'd31 && DrawY >= 10'd274 && DrawY <= 10'd401)begin
    TL_in_head = 1'b1;
    TL_head_x = DrawX - (left_head_X - 10'd32);
    TL_head_y = (DrawY - 10'd274) / 10'd2;
    TL_head_row_bits = sprite_rom[10'd576 + TL_head_y];
    TL_head_pixel_color = TL_head_row_bits[127 - 2*TL_head_x -: 2];
    end

    //tall right head. 
    if(!game_over && heads_visible && beam_volley == 2'd2 && DrawX >= right_head_X - 10'd32 && DrawX <= right_head_X + 10'd31 && DrawY >= 10'd274 && DrawY <= 10'd401)begin
    TR_in_head = 1'b1;
    TR_head_x = DrawX - (right_head_X - 10'd32);
    TR_head_y = (DrawY - 10'd274) / 10'd2;
    TR_head_row_bits = sprite_rom[10'd448 + TR_head_y];
    TR_head_pixel_color = TR_head_row_bits[127 - 2*TR_head_x -: 2];
    end


    //If any of the head sprites is activated then draw it.  
    head_on =(in_left_head && left_head_pixel_color == 2'b01) ||(in_right_head && right_head_pixel_color == 2'b01) ||(in_down_head && down_head_pixel_color == 2'b01) || (in_up_head && up_head_pixel_color == 2'b01) || (UL_in_head && UL_head_pixel_color == 2'b01)
    || (UR_in_head && UR_head_pixel_color == 2'b01) || (LL_in_head && LL_head_pixel_color == 2'b01) || (LR_in_head && LR_head_pixel_color == 2'b01) || (TL_in_head && TL_head_pixel_color == 2'b01) || (TR_in_head && TR_head_pixel_color == 2'b01);
end







/*
Based on where the current pixel is on the screen and when, assign its RGB color. 

Event Color Priority: Game Over, Victory, Idle sprite, HP, laser heads, bones, health bar, arena border,
player heart, slam warning, slam spikes, laser beams, standard black background.

*/  
    always_comb
    begin:RGB_Display                
         
         
    if(game_over ==1 )begin    
    Red = 4'h0;
    Green = 4'h0;
    Blue = 4'h0;
     
    if(text_pixel_on) begin
     Red = 4'hf;
    Green = 4'hf;
    Blue = 4'hf;
    end

    else if ((ball_on && !gover_crack_pixel) || gover_burst_pixel)begin
    Red = 4'hF;
    end

     end

    else if (game_win) begin
    Red = 4'h0;
    Green = 4'h0;
    Blue = 4'h0;

    if ((bubble_on && !text_pixel_on) || (in_idle && idle_pixel_color == 2'b01)) begin
    Red = 4'hF;
    Green = 4'hF;
    Blue = 4'hF;
    end

    else if (in_idle && idle_pixel_color == 2'b11) begin
    Red = 4'hF;
    end
    end



    
    else if (in_idle && idle_pixel_color == 2'b01)begin
    Red = 4'hf;
    Green = 4'hf;
    Blue = 4'hf;
    end



    else if (text_pixel_on)begin
    Red = 4'hf;
    Green = 4'hf;
    Blue = 4'hf;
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
    if ((player_hit || (flash_timer != 4'd0)) && flash_color)begin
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
