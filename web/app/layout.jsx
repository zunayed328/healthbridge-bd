export const metadata = {
  title: 'HealthBridge BD — Admin Trust Intelligence',
  description: 'Counterfeit medicine reporting and federated learning monitor',
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body
        style={{
          margin: 0,
          fontFamily: 'system-ui, -apple-system, sans-serif',
          backgroundColor: '#f4f6f9',
          color: '#1a1d20',
        }}
      >
        {children}
      </body>
    </html>
  );
}
