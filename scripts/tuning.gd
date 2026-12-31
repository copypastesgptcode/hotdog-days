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
const CART_EDGE := 34.0        # closest the cart's middle gets to the screen edge
const AWNING_HALF_W := 26.0
const AWNING_HEIGHT := 40.0    # above the ground
const PUSHER_OFFSET := 27.0    # how far behind the cart the player stands
const PUSHER_SWAP_SPEED := 260.0
