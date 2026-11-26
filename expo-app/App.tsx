import { useState, type ComponentType } from 'react';
import { Pressable, StyleSheet, Text, Vibration, View, type ViewProps } from 'react-native';
import { isRunningInExpoGo, requireNativeView } from 'expo';
import { StatusBar } from 'expo-status-bar';
import { WebView, type WebViewMessageEvent } from 'react-native-webview';

const NativeGame: ComponentType<ViewProps> | null = isRunningInExpoGo()
  ? null
  : requireNativeView('TowerrushGame');
const previewUrl = process.env.EXPO_PUBLIC_GAME_URL || 'http://127.0.0.1:8877/';

function vibrate({ nativeEvent: { data } }: WebViewMessageEvent) {
  const match = /^vibrate:(\d{1,3})$/.exec(data);
  if (match) Vibration.vibrate(Math.min(150, Number(match[1])));
}

export default function App() {
  const [attempt, setAttempt] = useState(0);

  return (
    <View style={styles.screen}>
      <StatusBar hidden />
      {NativeGame ? (
        <NativeGame style={styles.screen} />
      ) : (
        <WebView
          key={attempt}
          source={{ uri: previewUrl }}
          style={styles.screen}
          onMessage={vibrate}
          mediaPlaybackRequiresUserAction={false}
          scrollEnabled={false}
          overScrollMode="never"
          renderError={() => <PreviewError retry={() => setAttempt(value => value + 1)} />}
        />
      )}
    </View>
  );
}

function PreviewError({ retry }: { retry: () => void }) {
  return (
    <View style={styles.error}>
      <Text style={styles.title}>Game preview unavailable</Text>
      <Text style={styles.help}>Connect your Android phone using USB or Wireless debugging, then run npm run phone on your PC.</Text>
      <Pressable accessibilityRole="button" onPress={retry} style={styles.button}>
        <Text style={styles.buttonText}>Retry</Text>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: '#162b3a' },
  error: { flex: 1, justifyContent: 'center', alignItems: 'center', padding: 28, gap: 16, backgroundColor: '#162b3a' },
  title: { color: '#fff7ed', fontWeight: '700', fontSize: 23, textAlign: 'center' },
  help: { color: '#d0e2e4', fontSize: 16, lineHeight: 23, textAlign: 'center' },
  button: { backgroundColor: '#ffda9d', borderRadius: 12, paddingHorizontal: 26, paddingVertical: 12 },
  buttonText: { color: '#17313f', fontWeight: '700', fontSize: 16 },
});
