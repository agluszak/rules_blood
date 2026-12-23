#include <stdio.h>
#include "capi_shared.h"

int main(void) {
    int32_t res = smoke_mul(7, 8);
    if (res != 56) {
        fprintf(stderr, "expected 56, got %d\n", res);
        return 1;
    }
    return 0;
}
