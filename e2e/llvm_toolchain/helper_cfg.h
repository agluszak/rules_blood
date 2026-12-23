#ifndef HELPER_CFG_H
#define HELPER_CFG_H

#ifndef HERMETIC_LLVM_BONUS
#error "Expected CcInfo define HERMETIC_LLVM_BONUS"
#endif

static inline int64_t helper_bonus(void) {
    return HERMETIC_LLVM_BONUS;
}

#endif
