import { useEffect, useState, useRef } from 'react'
import Head from 'next/head'
import CalendarView from '../components/CalendarView'
import ReconnectingWebSocket from 'reconnecting-websocket'

export interface CalendarEvent {
  title: string
  start: string
  end?: string
  allDay: boolean
  emphasis?: string
  todo?: string
  tags?: string[]
  priority?: number
  file: string
  type: 'single' | 'period' | 'deadline'
}

export interface EmphasisColor {
  marker: string
  foreground: string
  background?: string
}

export interface Config {
  dailiesDirectory: string
  emphasisColors: EmphasisColor[]
  backgroundColor?: string
  calendarBackground?: string
  borderColor?: string
  headerBackground?: string
  todayBackground?: string
  weekendBackground?: string
  eventDefaultColor?: string
  eventDefaultTextColor?: string
  fontFamily?: string
  fontSize?: string
  dayMaxEvents?: number
  locale?: string
  translations?: {
    title?: string
    connected?: string
    disconnected?: string
    refresh?: string
    fullscreen?: string
    events?: string
    more?: string
    disconnectTitle?: string
    disconnectMessage?: string
  }
  holidays?: Array<[string, string]>  // Array of [date, name] tuples
  disconnectTitle?: string
  disconnectMessage?: string
}

export default function Home() {
  const [events, setEvents] = useState<CalendarEvent[]>([])
  const [config, setConfig] = useState<Config | null>(null)
  const [dailyDates, setDailyDates] = useState<string[]>([])
  const [connected, setConnected] = useState(false)
  const [showDisconnected, setShowDisconnected] = useState(false)
  const [isFullscreen, setIsFullscreen] = useState(false)
  const wsRef = useRef<ReconnectingWebSocket | null>(null)
  const containerRef = useRef<HTMLDivElement>(null)
  const disconnectTimerRef = useRef<NodeJS.Timeout | null>(null)

  useEffect(() => {
    // Listen for fullscreen changes (ESC exits fullscreen)
    const handleFullscreenChange = () => {
      setIsFullscreen(!!document.fullscreenElement)
    }

    document.addEventListener('fullscreenchange', handleFullscreenChange)
    return () => {
      document.removeEventListener('fullscreenchange', handleFullscreenChange)
    }
  }, [])

  const toggleFullscreen = async () => {
    if (!document.fullscreenElement) {
      await containerRef.current?.requestFullscreen()
      setIsFullscreen(true)
    } else {
      await document.exitFullscreen()
      setIsFullscreen(false)
    }
  }

  useEffect(() => {
    // Initialize WebSocket connection
    wsRef.current = new ReconnectingWebSocket('ws://localhost:35913')

    wsRef.current.addEventListener('open', () => {
      console.log('Connected to Emacs org-calendar')
      setConnected(true)
      setShowDisconnected(false)
      // Clear disconnect timer if reconnected
      if (disconnectTimerRef.current) {
        clearTimeout(disconnectTimerRef.current)
        disconnectTimerRef.current = null
      }
    })

    wsRef.current.addEventListener('message', (event) => {
      const message = JSON.parse(event.data)

      switch (message.type) {
        case 'calendar-data':
          console.log('Received calendar data:', message.data.events?.length, 'events')
          setEvents(message.data.events || [])
          setDailyDates(message.data.dailyDates || [])
          console.log('Daily dates with files:', message.data.dailyDates?.length || 0)
          break

        case 'config':
          console.log('Received config:', message.data)
          console.log('dayMaxEvents from config:', message.data.dayMaxEvents)
          setConfig(message.data)
          break

        case 'daily-opened':
          console.log('Daily note opened:', message.data.date)
          break

        default:
          console.warn('Unknown message type:', message.type)
      }
    })

    wsRef.current.addEventListener('close', () => {
      console.log('Disconnected from Emacs')
      setConnected(false)
      // Show disconnection screen after 3 seconds (to avoid flashing during brief reconnects)
      disconnectTimerRef.current = setTimeout(() => {
        setShowDisconnected(true)
      }, 3000)  // 3 second delay to avoid flashing during auto-reconnect
    })

    wsRef.current.addEventListener('error', (error) => {
      console.error('WebSocket error:', error)
    })

    // Cleanup
    return () => {
      if (disconnectTimerRef.current) {
        clearTimeout(disconnectTimerRef.current)
      }
      wsRef.current?.close()
    }
  }, [])

  const handleDateClick = (date: string) => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      console.log('Requesting to open daily note for:', date)
      wsRef.current.send(JSON.stringify({
        command: 'open-daily',
        data: { date }
      }))
    }
  }

  const handleEventClick = (file: string) => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      console.log('Requesting to open event file:', file)
      wsRef.current.send(JSON.stringify({
        command: 'open-file',
        data: { file }
      }))
    }
  }

  const handleRefresh = () => {
    if (wsRef.current?.readyState === WebSocket.OPEN) {
      console.log('Requesting calendar refresh')
      wsRef.current.send(JSON.stringify({
        command: 'refresh',
        data: {}
      }))
    }
  }

  // Helper function to get translated text
  const t = (key: keyof NonNullable<Config['translations']>, fallback: string) => {
    return config?.translations?.[key] || fallback
  }

  return (
    <>
      <Head>
        <title>{t('title', 'Org Calendar')}</title>
      </Head>

      <div ref={containerRef} style={{
        padding: isFullscreen ? '0' : '20px',
        height: '100vh',
        backgroundColor: isFullscreen ? 'white' : '#f5f5f5'
      }}>
        {!isFullscreen && (
          <div style={{ marginBottom: '10px', display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
            <h1 style={{ display: 'inline-block', margin: 0 }}>
              {t('title', 'Org Calendar')}
            </h1>
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
              <span style={{
                padding: '5px 10px',
                borderRadius: '4px',
                backgroundColor: connected ? '#4caf50' : '#f44336',
                color: 'white',
                fontSize: '12px',
                height: '28px',
                display: 'flex',
                alignItems: 'center'
              }}>
                {connected ? t('connected', 'Connected') : t('disconnected', 'Disconnected')}
              </span>
              <button onClick={handleRefresh} style={{ height: '28px' }}>{t('refresh', 'Refresh')}</button>
              <button onClick={toggleFullscreen} style={{ height: '28px' }}>{t('fullscreen', 'Fullscreen (ESC to exit)')}</button>
              <span style={{ color: '#666', fontSize: '14px' }}>
                {events.length} {t('events', 'events')}
              </span>
            </div>
          </div>
        )}

        <CalendarView
          events={events}
          config={config}
          dailyDates={dailyDates}
          holidays={config?.holidays || []}
          onDateClick={handleDateClick}
          onEventClick={handleEventClick}
          isFullscreen={isFullscreen}
          onToggleFullscreen={toggleFullscreen}
        />

        {/* Disconnection overlay */}
        {showDisconnected && (
          <div style={{
            position: 'fixed',
            top: 0,
            left: 0,
            right: 0,
            bottom: 0,
            background: 'linear-gradient(135deg, #1a1a2e 0%, #16213e 100%)',
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            zIndex: 9999,
            animation: 'fadeIn 0.5s ease-in'
          }}>
            {/* Artistic gradient circles */}
            <svg
              width="300"
              height="300"
              viewBox="0 0 300 300"
              style={{
                marginBottom: '40px',
                filter: 'drop-shadow(0 10px 30px rgba(0,0,0,0.3))'
              }}
            >
              <circle cx="100" cy="120" r="60" fill="url(#grad2)" opacity="0.8" />
              <circle cx="200" cy="150" r="50" fill="url(#grad3)" opacity="0.7" />
              <circle cx="150" cy="200" r="45" fill="url(#grad4)" opacity="0.75" />

              <defs>
                <linearGradient id="grad2" x1="0%" y1="0%" x2="100%" y2="100%">
                  <stop offset="0%" style={{ stopColor: '#f093fb', stopOpacity: 1 }} />
                  <stop offset="100%" style={{ stopColor: '#f5576c', stopOpacity: 1 }} />
                </linearGradient>
                <linearGradient id="grad3" x1="0%" y1="0%" x2="100%" y2="100%">
                  <stop offset="0%" style={{ stopColor: '#4facfe', stopOpacity: 1 }} />
                  <stop offset="100%" style={{ stopColor: '#00f2fe', stopOpacity: 1 }} />
                </linearGradient>
                <linearGradient id="grad4" x1="0%" y1="0%" x2="100%" y2="100%">
                  <stop offset="0%" style={{ stopColor: '#43e97b', stopOpacity: 1 }} />
                  <stop offset="100%" style={{ stopColor: '#38f9d7', stopOpacity: 1 }} />
                </linearGradient>
              </defs>
            </svg>

            {/* Message */}
            <div style={{
              textAlign: 'center',
              color: 'white',
              maxWidth: '500px',
              padding: '0 20px'
            }}>
              <h1 style={{
                fontSize: '48px',
                fontWeight: '300',
                margin: '0 0 20px 0',
                fontFamily: '-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif',
                letterSpacing: '-0.02em'
              }}>
                {config?.disconnectTitle || 'Disconnected'}
              </h1>
              <p style={{
                fontSize: '20px',
                fontWeight: '300',
                margin: '0',
                opacity: 0.9,
                lineHeight: '1.6'
              }}>
                {config?.disconnectMessage || 'Emacs has closed the connection.\nYou can safely close this tab.'}
              </p>
            </div>
          </div>
        )}
      </div>

      <style jsx>{`
        @keyframes fadeIn {
          from {
            opacity: 0;
          }
          to {
            opacity: 1;
          }
        }
      `}</style>
    </>
  )
}
