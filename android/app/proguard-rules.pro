# R8 из AGP 9 по правилу "-keep class X" без членов больше не сохраняет
# конструктор по умолчанию. Room и WorkManager создают эти классы рефлексией,
# правила из room-runtime 2.5.0 / work-runtime 2.8.1 конструктор не указывают —
# release падал на старте: "Failed to create an instance of class
# androidx.work.impl.WorkDatabase" (androidx.startup.InitializationProvider).
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
-keep class * extends androidx.work.InputMerger {
    <init>();
}
