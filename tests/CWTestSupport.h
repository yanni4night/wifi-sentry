#import <Foundation/Foundation.h>

void CWAssertTrueAtLine(BOOL condition, NSString *expression, NSInteger line);
void CWAssertEqualObjectsAtLine(id actual, id expected, NSInteger line);
void CWAssertEqualIntegersAtLine(NSInteger actual, NSInteger expected, NSInteger line);
NSInteger CWTestFailureCount(void);

#define CWAssertTrue(expr) CWAssertTrueAtLine((expr), @#expr, __LINE__)
#define CWAssertEqualObjects(actual, expected) CWAssertEqualObjectsAtLine((actual), (expected), __LINE__)
#define CWAssertEqualIntegers(actual, expected) CWAssertEqualIntegersAtLine((actual), (expected), __LINE__)
