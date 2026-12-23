#include <stdint.h>
#include "helper_cfg.h"

int64_t c_add_bonus(int64_t x) {
    return x + helper_bonus();
}
