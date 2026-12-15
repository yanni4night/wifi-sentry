#include <stdio.h>
#import "CWTestSupport.h"

static NSInteger gFailures = 0;

NSInteger CWTestFailureCount(void) {
    return gFailures;
}

void CWAssertTrueAtLine(BOOL condition, NSString *expression, NSInteger line) {
    if (condition) {
        return;
    }
    gFailures += 1;
    fprintf(stderr, "FAIL (line %ld): expected true: %s\n", (long)line, expression.UTF8String);
}

void CWAssertEqualObjectsAtLine(id actual, id expected, NSInteger line) {
    if ((actual == expected) || [actual isEqual:expected]) {
        return;
    }
    gFailures += 1;
    fprintf(stderr, "FAIL (line %ld): expected <%s> but got <%s>\n",
            (long)line,
            [[expected description] UTF8String] ?: "(null)",
            [[actual description] UTF8String] ?: "(null)");
}

void CWAssertEqualIntegersAtLine(NSInteger actual, NSInteger expected, NSInteger line) {
    if (actual == expected) {
        return;
    }
    gFailures += 1;
    fprintf(stderr, "FAIL (line %ld): expected %ld but got %ld\n",
            (long)line, (long)expected, (long)actual);
}
