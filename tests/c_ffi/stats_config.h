#ifndef STATS_CONFIG_H
#define STATS_CONFIG_H

#ifndef STATS_EXTRA_BIAS
#error "Expected CcInfo define STATS_EXTRA_BIAS to be forwarded to c_srcs"
#endif

static inline double stats_apply_bias(double value) {
    return value + (STATS_EXTRA_BIAS);
}

#endif
