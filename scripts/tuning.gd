extends RefCounted
## Every number that affects how the game feels. Distances are in pixels on a
## 640 x 360 screen, times in seconds.

const SCREEN_W := 640.0
const GROUND_Y := 322.0

# Cart
const CART_MAX_SPEED := 210.0
const CART_ACCEL := 460.0      # getting rolling
const CART_BRAKE := 560.0      # rolling to a stop with no key held
const CART_TURN := 900.0       # pushing against the current roll
const CART_EDGE := 64.0        # closest the cart's middle gets to the screen edge
const AWNING_HALF_W := 36.0
const AWNING_HEIGHT := 70.0    # above the ground
const PUSHER_OFFSET := 48.0    # how far behind the cart the player stands
const PUSHER_SWAP_SPEED := 420.0
const RUN_CYCLE_PX := 76.0      # distance covered by one full run cycle

# Buildings: three of them, with alleys between. Storeys are 80 pixels (10 feet).
const BUILDINGS := [Vector2(0, 150), Vector2(245, 395), Vector2(490, 640)]  # left, right
const STOREY := 80.0
const WINDOW_SIZE := Vector2(24, 38)

# Throws
const FIRST_THROW := 1.0
const THROW_WARNING := 0.9     # window flashes before someone comes out
const LANDING_GAP := 2.4       # time between one landing and the next
const THROW_GRAVITY := 180.0
const PEAK_HIGHEST := 15.0     # top of the arc, measured from the top of the screen
const PEAK_LOWEST := 100.0
const LAND_MIN := 50.0
const LAND_MAX := 590.0
const REACH_SLACK := 0.55      # seconds of leeway when choosing a reachable landing spot
const REACH_SHARE := 0.85      # share of the cart's possible travel a throw may demand

# Catching
const CATCH_MARGIN := 10.0     # forgiveness either side of the awning
const CATCH_DEPTH := 16.0      # how far past the awning still counts
const BOUNCE_UP := 150.0
const BOUNCE_SIDE := 75.0
const BOUNCE_GRAVITY := 420.0
const ESCAPE_SPEED := 150.0

# Round
const ROUND_TIME := 60.0
const LAST_LANDING := 59.3     # nobody is thrown who would land after this
const RESULT_DELAY := 1.2      # pause between time running out and the score
