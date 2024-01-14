$NetBSD$

--- a/src/uxa/intel.h	2014-12-09 20:41:25.000000000 +0000
+++ b/src/uxa/intel.h
@@ -196,7 +196,10 @@ typedef struct intel_screen_private {
 
 	int colorKey;
 	XF86VideoAdaptorPtr adaptor;
+
+#if !HAVE_NOTIFY_FD
 	ScreenBlockHandlerProcPtr BlockHandler;
+#endif
 	Bool overlayOn;
 
 	struct {
