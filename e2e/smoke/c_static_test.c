#include <stdio.h>
#include "capi_static.h"

int main(void) {
    int32_t res = smoke_mul(6, 7);
    if (res != 42) {
        fprintf(stderr, "expected 42, got %d\n", res);
        return 1;
    }
    return 0;
}
