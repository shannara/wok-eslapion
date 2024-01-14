$NetBSD$

--- a/src/sna/sna.h	2014-12-20 13:29:05.000000000 +0000
+++ b/src/sna/sna.h
@@ -364,8 +364,10 @@ struct sna {
 	EntityInfoPtr pEnt;
 	const struct intel_device_info *info;
 
+#if !HAVE_NOTIFY_FD
 	ScreenBlockHandlerProcPtr BlockHandler;
 	ScreenWakeupHandlerProcPtr WakeupHandler;
+#endif
 	CloseScreenProcPtr CloseScreen;
 
 	PicturePtr clear;
