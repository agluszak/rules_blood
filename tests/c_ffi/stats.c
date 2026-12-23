#include <stddef.h>
#include "stats_config.h"

double stats_mean(const double *xs, size_t n) {
    double total = 0.0;
    for (size_t i = 0; i < n; i++) {
        total += xs[i];
    }
    return n > 0 ? stats_apply_bias(total / (double)n) : 0.0;
}
