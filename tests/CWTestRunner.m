#include <stdio.h>
#import <Foundation/Foundation.h>
#import "CWTestSupport.h"
#import "CWTestSuites.h"

int main(void) {
    @autoreleasepool {
        CWRunDecisionTests();
        CWRunConfigStoreTests();
        CWRunWiFiMonitorTests();
        CWRunLoginItemTests();
        NSInteger failures = CWTestFailureCount();
        if (failures == 0) {
            printf("ALL TESTS PASSED\n");
            return 0;
        }
        fprintf(stderr, "%ld TEST(S) FAILED\n", (long)failures);
        return 1;
    }
}
