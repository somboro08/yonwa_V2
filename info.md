599286773705317, FrameCompleted=599286776323086, DequeueBufferDuration=3012423, QueueBufferDuration=491308, GpuCompleted=599286776323086, SwapBuffersCompleted=599286774769740, DisplayPresentTime=0, CommandSubmissionCompleted=599286773705317,

══╡ EXCEPTION CAUGHT BY RENDERING LIBRARY ╞═════════════════════════════════════════════════════════
The following assertion was thrown during layout:
A RenderFlex overflowed by 1.4 pixels on the bottom.

The relevant error-causing widget was:
  Column Column:file:///C:/Users/LENOVO/experiences_app/lib/widgets/app_navigation.dart:116:16

The overflowing RenderFlex has an orientation of Axis.vertical.
The edge of the RenderFlex that is overflowing has been marked in the rendering with a yellow and
black striped pattern. This is usually caused by the contents being too big for the RenderFlex.
Consider applying a flex factor (e.g. using an Expanded widget) to force the children of the
RenderFlex to fit within the available space instead of being sized to their natural size.
This is considered an error condition because it indicates that there is content that cannot be
seen. If the content is legitimately bigger than the available space, consider clipping it with a
ClipRect widget before putting it in the flex, or using a scrollable container rather than a Flex,
like a ListView.
The specific RenderFlex in question is: RenderFlex#84193 relayoutBoundary=up6 OVERFLOWING:
  creator: Column ← Padding ← DecoratedBox ← ConstrainedBox ← Container ← Padding ← AppSidebar ← Row ←
    KeyedSubtree-[GlobalKey#0e25e] ← _BodyBuilder ← MediaQuery ← LayoutId-[<_ScaffoldSlot.body>] ← ⋯
  parentData: offset=Offset(1.0, 21.0) (can use size)
  constraints: BoxConstraints(w=66.0, 0.0<=h<=218.6)
  size: Size(66.0, 218.6)
  direction: vertical
  mainAxisAlignment: spaceEvenly
  mainAxisSize: max
  crossAxisAlignment: center
  verticalDirection: down
  spacing: 0.0
◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤◢◤
════════════════════════════════════════════════════════════════════════════════════════════════════

The Flutter DevTools debugger and profiler on TECNO KM4 is available at:
http://127.0.0.1:9101?uri=http://127.0.0.1:4193/R1Rg1AmFdQ8=/
D/LogUtil (32422): mLogd_enable
D/ProfileInstaller(32422): Installing profile for com.example.experiences_app
D/mali_gralloc(32422): register: id=2840003052f, handle=0xb400007de0122060, importpid=32422
D/mali_gralloc(32422): unregister: id=2840003052e, handle=0xb400007cc2816ce0, base=0x0, importpid=32422, clone_count=0
E/mali_gralloc(32422): Requested R8 format is not supported with this allocator. R8 format is only supported with the AIDL allocator
E/mali_gralloc(32422): ERROR: Unrecognized and/or unsupported format R8 and usage TEXTURE + RENDER + HWC
E/mali_gralloc(32422): ERROR: Unrecognized and/or unsupported format RGBA_10101010 and usage TEXTURE + RENDER + HWC
E/mali_gralloc(32422): Requested R8 format is not supported with this allocator. R8 format is only supported with the AIDL allocator
E/mali_gralloc(32422): ERROR: Unrecognized and/or unsupported format R8 and usage TEXTURE + RENDER + HWC
E/mali_gralloc(32422): ERROR: Unrecognized and/or unsupported format RGBA_10101010 and usage TEXTURE + RENDER + HWC
E/Surface (32422): freeAllBuffers: 1 buffers were freed while being dequeued!
D/mali_gralloc(32422): unregister: id=28400030523, handle=0xb400007d8c3a5860, base=0x0, importpid=32422, clone_count=0
D/mali_gralloc(32422): unregister: id=28400030524, handle=0xb400007d8c3a5940, base=0x0, importpid=32422, clone_count=0
D/mali_gralloc(32422): unregister: id=28400030525, handle=0xb400007d8c3a5a20, base=0x0, importpid=32422, clone_count=0
D/mali_gralloc(32422): register: id=28400030534, handle=0xb400007d8c3a5860, importpid=32422
D/mali_gralloc(32422): register: id=28400030534, handle=0xb400007d8c3a5940, importpid=32422
D/mali_gralloc(32422): unregister: id=28400030534, handle=0xb400007d8c3a5940, base=0x0, importpid=32422, clone_count=1
D/mali_gralloc(32422): register: id=28400030535, handle=0xb400007d8c3a5940, importpid=32422
D/mali_gralloc(32422): register: id=28400030535, handle=0xb400007d8c3a5a20, importpid=32422
D/mali_gralloc(32422): unregister: id=28400030535, handle=0xb400007d8c3a5a20, base=0x0, importpid=32422, clone_count=1
D/mali_gralloc(32422): register: id=28400030536, handle=0xb400007d8c3a5a20, importpid=32422
D/mali_gralloc(32422): register: id=28400030536, handle=0xb400007d8c3a5da0, importpid=32422
D/mali_gralloc(32422): unregister: id=28400030536, handle=0xb400007d8c3a5da0, base=0x0, importpid=32422, clone_count=1
D/mali_gralloc(32422): register: id=28400030537, handle=0xb400007d8c3a5da0, importpid=32422
D/mali_gralloc(32422): register: id=28400030537, handle=0xb400007d8c3a5e80, importpid=32422
D/mali_gralloc(32422): unregister: id=28400030537, handle=0xb400007d8c3a5e80, base=0x0, importpid=32422, clone_count=1
D/mali_gralloc(32422): register: id=28400030538, handle=0xb400007d8c3a5e80, importpid=32422
D/mali_gralloc(32422): register: id=28400030538, handle=0xb400007d8c3a5f60, importpid=32422
D/mali_gralloc(32422): unregister: id=28400030538, handle=0xb400007d8c3a5f60, base=0x0, importpid=32422, clone_count=1
D/mali_gralloc(32422): unregister: id=28400030522, handle=0xb400007d8c3a54e0, base=0x0, importpid=32422, clone_count=0
D/mali_gralloc(32422): unregister: id=28400030526, handle=0xb400007d8c3a5b00, base=0x0, importpid=32422, clone_count=0
I/Choreographer(32422): Skipped 33 frames!  The application may be doing too much work on its main thread.
D/os.LiceInfo(32422): instance successfully. com.transsion.message.bank.v1.MessageBankLice@31f9f4a from com.transsion.message.bank.IMessageBankLice
D/TextSelection(32422): call hasMessage cause invalidateCache
D/os.SingleLice(32422): instance successfully. com.transsion.dragdrop.v1.DragDropLice@3406616 from com.transsion.dragdrop.DragDropLiceFactory
D/os.SingleLiceFactory(32422): instance successfully. com.transsion.dragdrop.v1.DragDropLice@3406616 from android.view.IViewLice
D/os.LiceInfo(32422): instance successfully. com.transsion.view.ViewLice@c8a5b97 from android.view.IViewLice
W/WindowOnBackDispatcher(32422): OnBackInvokedCallback is not enabled for the application.
W/WindowOnBackDispatcher(32422): Set 'android:enableOnBackInvokedCallback="true"' in the application manifest.
D/TextSelection(32422): onUseCache cache=false
W/AidlConversionCppNdk(32422): aidl2legacy_AudioChannelLayout_audio_channel_mask_t: no legacy output audio_channel_mask_t found for AudioChannelLayout{layoutMask: 16}
I/AudioRecord(32422): set(): inputSource 0, sampleRate 16000, format 0x1, channelMask 0x10, frameCount 2560, notificationFrames 0, sessionId 0, transferType 0, flags 0, attributionSource AttributionSourceState{pid: 32422, uid: 10315, deviceId: 0, packageName: com.example.experiences_app, attributionTag: (null), token: binder:0xb400007cbe56b590, renouncedPermissions: [], next: []}uid -1, pid -1
I/AudioRecord(32422): Set mSessionId:0 app name:com.example.experiences_app
I/AudioRecord(32422): mTranOpPackageName = com.example.experiences_app packageName = com.example.experiences_app
D/TranMagiqueSon(32422): TranMagiqueSon+ OpPackageName = com.example.experiences_app
D/TranMagiqueSon(32422): magiqueSonInit mMagiueSonModeParam[0].mModeType = 1,mMagiueSonModeParam[0].mModeTempo 100,            mMagiueSonModeParam[0].mModePitch = -25,mMagiueSonModeParam[0].mModeRate = 100
D/TranMagiqueSon(32422): magiqueSonInit mMagiueSonModeParam[1].mModeType = 2,mMagiueSonModeParam[1].mModeTempo 100,            mMagiueSonModeParam[1].mModePitch = -50,mMagiueSonModeParam[1].mModeRate = 100
D/TranMagiqueSon(32422): magiqueSonInit mMagiueSonModeParam[2].mModeType = 3,mMagiueSonModeParam[2].mModeTempo 100,            mMagiueSonModeParam[2].mModePitch = 60,mMagiueSonModeParam[2].mModeRate = 100
D/TranMagiqueSon(32422): magiqueSonInit mMagiueSonModeParam[3].mModeType = 4,mMagiueSonModeParam[3].mModeTempo 100,            mMagiueSonModeParam[3].mModePitch = 100,mMagiueSonModeParam[3].mModeRate = 100
D/TranMagiqueSon(32422): magiqueSonInit- mModeSize = 4
D/AudioRecord(32422): mSupportTranGVoice = false
W/AidlConversionCppNdk(32422): aidl2legacy_AudioChannelLayout_audio_channel_mask_t: no legacy output audio_channel_mask_t found for AudioChannelLayout{layoutMask: 16}
I/AudioRecord(32422): start(7447): sync event 0 trigger session 0
I/AudioRecord(32422): start mClientAttributionSource.uid:10315 mClientAttributionSource.pid:32422  mSessionId:41049 app name:com.example.experiences_app
W/AidlConversionCppNdk(32422): aidl2legacy_AudioChannelLayout_audio_channel_mask_t: no legacy output audio_channel_mask_t found for AudioChannelLayout{layoutMask: 16}
I/Choreographer(32422): Skipped 35 frames!  The application may be doing too much work on its main thread.
E/flutter (32422): [ERROR:flutter/runtime/dart_vm_initializer.cc(40)] Unhandled Exception: WebSocketChannelException: WebSocketException: Connection to 'https://api.deepgram.com:0/v1/listen?access_token=27d88f348643d977c4609cdb17d84960ecc1d131&model=nova-2&language=fr&interim_results=true&encoding=linear16&sample_rate=16000&channels=1&punctuate=true&utt_split=true#' was not upgraded to websocket
E/flutter (32422):