#import <Foundation/Foundation.h>
#import <ServiceManagement/ServiceManagement.h>
#import "CWTestSupport.h"
#import "CWLoginItemManager.h"

static void testEnabledMapsToUnregister(void) {
    CWAssertEqualIntegers(CWLoginItemStatusFromSMAppServiceStatus(SMAppServiceStatusEnabled),
                          CWLoginItemStatusEnabled);
    CWAssertEqualIntegers(CWLoginItemToggleActionForStatus(SMAppServiceStatusEnabled),
                          CWLoginItemToggleActionUnregister);
}

static void testRequiresApprovalShowsGuidance(void) {
    // 已登记、等待批准：既不再注册也不再注销，只提示用户去系统设置。
    CWAssertEqualIntegers(CWLoginItemStatusFromSMAppServiceStatus(SMAppServiceStatusRequiresApproval),
                          CWLoginItemStatusRequiresApproval);
    CWAssertEqualIntegers(CWLoginItemToggleActionForStatus(SMAppServiceStatusRequiresApproval),
                          CWLoginItemToggleActionShowGuidance);
}

static void testNotRegisteredMapsToRegister(void) {
    CWAssertEqualIntegers(CWLoginItemStatusFromSMAppServiceStatus(SMAppServiceStatusNotRegistered),
                          CWLoginItemStatusNotRegistered);
    CWAssertEqualIntegers(CWLoginItemToggleActionForStatus(SMAppServiceStatusNotRegistered),
                          CWLoginItemToggleActionRegister);
}

static void testNotFoundMapsToRegister(void) {
    CWAssertEqualIntegers(CWLoginItemStatusFromSMAppServiceStatus(SMAppServiceStatusNotFound),
                          CWLoginItemStatusNotRegistered);
    CWAssertEqualIntegers(CWLoginItemToggleActionForStatus(SMAppServiceStatusNotFound),
                          CWLoginItemToggleActionRegister);
}

static void testUnknownStatusIsTreatedAsNotRegistered(void) {
    CWAssertEqualIntegers(CWLoginItemStatusFromSMAppServiceStatus((SMAppServiceStatus)99),
                          CWLoginItemStatusNotRegistered);
    CWAssertEqualIntegers(CWLoginItemToggleActionForStatus((SMAppServiceStatus)99),
                          CWLoginItemToggleActionRegister);
}

void CWRunLoginItemTests(void) {
    testEnabledMapsToUnregister();
    testRequiresApprovalShowsGuidance();
    testNotRegisteredMapsToRegister();
    testNotFoundMapsToRegister();
    testUnknownStatusIsTreatedAsNotRegistered();
}
