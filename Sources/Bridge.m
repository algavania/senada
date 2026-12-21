#import "Bridge.h"
#import <objc/runtime.h>

// Undocumented AppKit entry points. Fail closed on signature changes.
static SEL selectorForBar(BOOL show) {
    return NSSelectorFromString(show ? @"presentSystemModalTouchBar:systemTrayItemIdentifier:"
                                     : @"dismissSystemModalTouchBar:");
}

static BOOL compatible(BOOL show) {
    NSMethodSignature *signature = [NSTouchBar methodSignatureForSelector:selectorForBar(show)];
    if (!signature || signature.numberOfArguments != (show ? 4 : 3)
        || strcmp(signature.methodReturnType, @encode(void))) return NO;
    for (NSUInteger i = 2; i < signature.numberOfArguments; ++i) {
        if ([signature getArgumentTypeAtIndex:i][0] != '@') return NO;
    }
    return YES;
}

BOOL SenadaBarSupported(void) {
    return compatible(YES) && compatible(NO);
}

BOOL SenadaSetBar(NSTouchBar *bar, BOOL show) {
    if (!SenadaBarSupported()) return NO;
    @try {
        SEL selector = selectorForBar(show);
        NSInvocation *call = [NSInvocation invocationWithMethodSignature:
                              [NSTouchBar methodSignatureForSelector:selector]];
        call.selector = selector;
        [call setArgument:&bar atIndex:2];
        if (show) {
            id trayItem = nil;
            [call setArgument:&trayItem atIndex:3];
        }
        [call invokeWithTarget:NSTouchBar.class];
        return YES;
    } @catch (NSException *exception) {
        NSLog(@"Senada: Touch Bar unavailable (%@)", exception.name);
        return NO;
    }
}
