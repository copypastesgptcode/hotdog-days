extends RefCounted
## Every number that affects how the game feels. Distances are in pixels on a
## 640 x 360 screen, times in seconds.

const SCREEN_W := 640.0
const GROUND_Y := 334.0

# Cart
const CART_MAX_SPEED := 182.0
const CART_ACCEL := 320.0      # getting rolling
const CART_BRAKE := 360.0      # rolling to a stop with no key held
const CART_TURN := 400.0       # pushing against the current roll
const CART_EDGE := 64.0        # closest the cart's middle gets to the screen edge
const AWNING_HALF_W := 36.0
const AWNING_HEIGHT := 70.0    # above the ground
const PUSHER_OFFSET := 48.0    # how far behind the cart the player stands
const PUSHER_SWAP_SPEED := 210.0   # running round to the other side
const RUN_CYCLE_PX := 76.0      # distance covered by one full run cycle

# Buildings: three of them, with alleys between. Storeys are 80 pixels (10 feet).
const BUILDINGS := [Vector2(0, 150), Vector2(245, 395), Vector2(490, 640)]  # left, right
const STOREY := 80.0
const WINDOW_SIZE := Vector2(24, 38)

# Throws
const FIRST_THROW := 1.0
const THROW_WARNING := 0.9     # the machine reaches for the window this long before the throw
const GAP_START := 2.1         # time between landings at the start of the round...
const GAP_END := 1.2           # ...shrinking to this by the end
const THROW_GRAVITY := 210.0
const PEAK_HIGHEST := 15.0     # top of the arc, measured from the top of the screen
const PEAK_LOWEST := 70.0
const LAND_MIN := 50.0
const LAND_MAX := 590.0
const SLACK_START := 0.55      # seconds of leeway when choosing a reachable landing spot,
const SLACK_END := 0.1         # nearly none by the end: some cannot be saved
const REACH_START := 0.92      # share of the cart's possible travel a throw may demand
const REACH_END := 1.0

# Catching
const CATCH_MARGIN := 5.0     # forgiveness either side of the awning
const CATCH_DEPTH := 16.0      # how far past the awning still counts
const BOUNCE_UP := 150.0
const BOUNCE_SIDE := 75.0
const BOUNCE_GRAVITY := 420.0
const ESCAPE_SPEED := 150.0

# Round
const ROUND_TIME := 60.0
const LAST_LANDING := 59.3     # nobody is thrown who would land after this
const RESULT_DELAY := 10.4     # from time running out to the score, with the ending between
const END_CALL := 0.8
const END_RISE := 2.4          # the view starts to climb
const END_SMOKE := 4.6         # hidden by smoke: the street is swapped for the city
const END_WIDE := 9.6          # the whole city is in view
const END_TUNE := 8.7          # the sad version of the tune begins, after the last answer
const END_ANSWERS := [3.0, 5.4, 6.3, 7.0, 8.2]

# Searchlight. Quiet sweeps have nobody landing during them; later ones overlap throws.
const SWEEPS := [
	{start = 9.0, quiet = true},
	{start = 22.0, quiet = false},
	{start = 34.0, quiet = false},
	{start = 45.0, quiet = false},
]
const SWEEP_WARNING := 1.6     # light flickers at the edge before moving
const SWEEP_CELL := 0.5        # it moves in jerks this far apart...
const SWEEP_JERK := 0.35       # ...each taking this long
const SWEEP_STEP_MIN := 50.0
const SWEEP_STEP_MAX := 95.0
const BEAM_HALF_W := 42.0
const SEEN_HALF_W := 20.0      # how much of the cart's middle has to be lit
const STARE_AFTER := 0.3       # light lingers after the strike lands
const DOWN_TIME := 2.7
const ALLEYS := [Vector2(150, 245), Vector2(395, 490)]
const HIDE_HALF_W := 27.0      # how close to the middle of an alley counts as hidden

# The machine. Heights are of its body, measured from the top of the screen.
const BODY_STAND := -42.0          # upright and walking: body above the screen
const BODY_SEARCH := -10.0         # upright and searching: the eye just shows
const BODY_CROUCH_HIGH := 92.0     # taking someone from the top row of windows
const BODY_CROUCH_LOW := 146.0     # and from the row below
const BODY_ATTACK := 104.0
const BODY_MIN_X := 110.0
const BODY_MAX_X := 530.0
const WALK_SPEED := 230.0          # top speed inside a burst; it stops and starts
const CHARGE_SPEED := 360.0        # coming for you
const STANCE_TALL := 60.0          # how far out the feet stand when upright
const STANCE_LOW := 112.0          # and when crouched right down
const STEP_TIME := 0.24
const STEP_TRIGGER := 40.0
const GRAB_AT := 0.35              # holds someone this long before letting go
const WINDOW_RANGE := 175.0        # furthest it moves between one window and the next
const RELEASE_OFFSET := Vector2(34, -34)

# Leg strike, timed from the moment you are seen
const STRIKE_LOCK := 0.63          # stops following you
const STRIKE_FALL := 0.82          # leg starts down
const STRIKE_LAND := 0.95
const STRIKE_HALF_W := 50.0

# Opening. The street runs on to the left of the screen, x from -1280 to 0.
const WALK_START := -1090.0
const REGULAR_FROM := -800.0       # your first customer sets off from here...
const REGULAR_SPEED := 42.0        # ...towards you
const STROLL_SPEED := 100.0        # no hurry, it is a lovely afternoon
const SUNSET_FROM := -930.0        # where the cart is when the light starts to go
const SUNSET_TO := 120.0
const DUSK_TINT := Color(0.60, 0.47, 0.46)
const OPENING_ZOOM := 2.0
const OPENING_LAMPS := [-1000.0, -776.0, -536.0, -324.0]
# Seconds after the cart reaches its spot
const SALE_ASK := 0.6              # then waits until you press space
const SALE_TOSS := 1.3
const SALE_CAUGHT := 1.85
const SALE_EAT := 2.5
const BODY_FALLS := 4.3
const BODY_LANDS := 4.6
const CALL_AT := 5.9
const LEGS_AT := [7.0, 7.5, 7.85]
const PULL_BACK_FROM := 7.1
const PULL_BACK_TO := 10.2
const PLAY_AT := 11.6
