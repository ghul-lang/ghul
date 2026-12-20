/* Declares the function itself, as a C program written first would. */
#include <stdio.h>
#include <stdlib.h>

#ifdef __cplusplus
extern "C"
#endif
int Query(char *Data, size_t *Length);

int main(void) {
    char Buffer[1024];
    size_t Size = sizeof(Buffer);

    if (Query(Buffer, &Size) == 0) {
        printf("failed to call Query\n");
        return 1;
    }

    fwrite(Buffer, 1, Size, stdout);
    putchar('\n');

    return 0;
}
