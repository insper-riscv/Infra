#include <math.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char** argv) {
    char buf[32];
    strncpy(buf, argc > 1 ? argv[1] : "glibc", sizeof buf - 1);
    buf[sizeof buf - 1] = '\0';
    printf("%s %f\n", buf, sqrt((double)argc));
    return 0;
}
