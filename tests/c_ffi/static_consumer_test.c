#include <stdio.h>
#include "capi_static.h"

int main(void) {
    int64_t sum = blood_add(20, 22);
    int64_t prod = blood_mul(6, 7);
    if (sum != 42 || prod != 42) {
        fprintf(stderr, "unexpected results: sum=%lld prod=%lld\n", (long long)sum, (long long)prod);
        return 1;
    }
    return 0;
}
