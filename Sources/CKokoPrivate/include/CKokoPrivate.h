// Copied from AeroSpace (MIT, Copyright (c) 2023 Nikita Bobko), Sources/PrivateApi/include/private.h.
#ifndef CKokoPrivate_h
#define CKokoPrivate_h

#import <ApplicationServices/ApplicationServices.h>

// Private but exported: the CoreGraphics window id behind an Accessibility window
// element. It is koko's live window identity (ADR-0004); if a future macOS drops
// it, this header is the one place to change.
AXError _AXUIElementGetWindow(AXUIElementRef element, uint32_t *identifier);

#endif
