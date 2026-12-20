#include "object.h"

#include <pthread.h>
#include <stdio.h>
#include <string.h>

static void *run(void *argument) {
    intptr_t wrong = 0;

    for (int i = 0; i < 20; i++) {
        wrong += work((intptr_t)argument) != 5006;
    }

    return (void *)wrong;
}

int main(void) {
    char text[] = "hello";
    uint8_t byte = 0;
    bool flag = false;
    uint16_t unit = 0;
    float number = 0;
    struct { int32_t left, right; } pair = { 3, 4 };

    printf("%d %d\n", add_bytes(-5, 250), add_shorts(-200, 100));
    printf("%d %d\n", to_ubyte(511), to_ushort(65537));
    printf("%llu\n", (unsigned long long)add_longs(-1, 3));
    printf("%ld %lu\n", (long)add_words(-9, 4), (unsigned long)add_uwords(6));
    printf("%g %g %u\n", add_floats(1.5f, 2.25), halve(5), to_uint(3e9));
    printf("%d\n", text_length(text, 10));
    printf("%d ", next(&byte, &flag, &unit, &number) == NULL);
    printf("%d %d %c %g\n", byte, flag, unit, number);
    printf("%d\n", left_of(&pair));

    collect();
    printf("%d\n", collected());

    pthread_t threads[8];
    intptr_t wrong = 0;

    for (intptr_t i = 0; i < 8; i++) {
        pthread_create(&threads[i], NULL, run, (void *)i);
    }

    for (int i = 0; i < 8; i++) {
        void *result;
        pthread_join(threads[i], &result);
        wrong += (intptr_t)result;
    }

    printf("%ld wrong\n", (long)wrong);

    return 0;
}
