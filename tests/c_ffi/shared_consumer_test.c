#include <stdio.h>
#include "capi_shared.h"

int main(void) {
    int64_t sum = blood_add(19, 23);
    int64_t prod = blood_mul(3, 14);
    if (sum != 42 || prod != 42) {
        fprintf(stderr, "unexpected results: sum=%lld prod=%lld\n", (long long)sum, (long long)prod);
        return 1;
    }
    return 0;
}
