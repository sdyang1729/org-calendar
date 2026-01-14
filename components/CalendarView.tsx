import { useRef, useEffect, useState } from 'react'
import FullCalendar from '@fullcalendar/react'
import dayGridPlugin from '@fullcalendar/daygrid'
import timeGridPlugin from '@fullcalendar/timegrid'
import interactionPlugin, { DateClickArg } from '@fullcalendar/interaction'
import multiMonthPlugin from '@fullcalendar/multimonth'
import { EventContentArg } from '@fullcalendar/core'
import koLocale from '@fullcalendar/core/locales/ko'
import { CalendarEvent, Config } from '../pages/index'

interface CalendarViewProps {
  events: CalendarEvent[]
  config: Config | null
  dailyDates: string[]
  holidays: Array<[string, string]>
  onDateClick: (date: string) => void
  onEventClick: (file: string) => void
  isFullscreen: boolean
  onToggleFullscreen: () => void
}

export default function CalendarView({
  events,
  config,
  dailyDates,
  holidays,
  onDateClick,
  onEventClick,
  isFullscreen,
  onToggleFullscreen
}: CalendarViewProps) {
  // Create a map for quick holiday lookup
  const holidayMap = new Map(holidays.map(([date, name]) => [date, name]))
  const calendarRef = useRef<FullCalendar>(null)
  const [selectedDate, setSelectedDate] = useState<Date>(new Date())

  // Update cell backgrounds when dailyDates changes
  useEffect(() => {
    if (dailyDates.length > 0) {
      updateCellBackgrounds()
    }
  }, [dailyDates])

  const updateCellBackgrounds = () => {
    // Find all day cells and update their backgrounds based on dailyDates
    const dayCells = document.querySelectorAll('.fc-daygrid-day')
    dayCells.forEach((cell: any) => {
      const dateStr = cell.getAttribute('data-date')
      if (dateStr) {
        const hasDailyFile = dailyDates.includes(dateStr)
        const today = new Date()
        const cellDate = new Date(dateStr)
        const isToday = cellDate.getDate() === today.getDate() &&
                        cellDate.getMonth() === today.getMonth() &&
                        cellDate.getFullYear() === today.getFullYear()

        if (isToday) {
          cell.style.backgroundColor = '#e3f2fd'
          cell.style.border = '2px solid #2196f3'
        } else if (hasDailyFile) {
          cell.style.backgroundColor = '#fffacd'
        } else {
          cell.style.backgroundColor = '#f9f9f9'
        }
      }
    })
  }

  const handleDatesSet = () => {
    // Called after calendar renders dates
    if (dailyDates.length > 0) {
      // Use setTimeout to ensure DOM is ready
      setTimeout(updateCellBackgrounds, 0)
    }
  }

  // Add keyboard navigation
  useEffect(() => {
    let currentDate = new Date()

    const handleKeyDown = (e: KeyboardEvent) => {
      if (!calendarRef.current) return

      const calendarApi = calendarRef.current.getApi()

      switch(e.key) {
        case 'ArrowLeft':
          e.preventDefault()
          currentDate.setDate(currentDate.getDate() - 1)
          calendarApi.gotoDate(currentDate)
          setSelectedDate(new Date(currentDate))
          break
        case 'ArrowRight':
          e.preventDefault()
          currentDate.setDate(currentDate.getDate() + 1)
          calendarApi.gotoDate(currentDate)
          setSelectedDate(new Date(currentDate))
          break
        case 'ArrowUp':
          e.preventDefault()
          currentDate.setDate(currentDate.getDate() - 7)
          calendarApi.gotoDate(currentDate)
          setSelectedDate(new Date(currentDate))
          break
        case 'ArrowDown':
          e.preventDefault()
          currentDate.setDate(currentDate.getDate() + 7)
          calendarApi.gotoDate(currentDate)
          setSelectedDate(new Date(currentDate))
          break
        case 'Enter':
          e.preventDefault()
          // Open daily note for selected date
          const year = currentDate.getFullYear()
          const month = String(currentDate.getMonth() + 1).padStart(2, '0')
          const day = String(currentDate.getDate()).padStart(2, '0')
          const dateStr = `${year}-${month}-${day}`
          onDateClick(dateStr)
          break
        case 't':
        case 'T':
          e.preventDefault()
          currentDate = new Date()
          calendarApi.today()
          setSelectedDate(new Date(currentDate))
          break
      }
    }

    window.addEventListener('keydown', handleKeyDown)
    return () => window.removeEventListener('keydown', handleKeyDown)
  }, [])

  // Format events for FullCalendar
  const formattedEvents = events.map((event, index) => ({
    id: `event-${index}`,
    title: event.title,
    start: event.start,
    end: event.end,
    allDay: event.allDay,
    extendedProps: {
      emphasis: event.emphasis,
      todo: event.todo,
      tags: event.tags,
      priority: event.priority,
      file: event.file,
      type: event.type
    },
    // Apply emphasis colors with default black text
    backgroundColor: getEmphasisBackgroundColor(event.emphasis, config),
    borderColor: getEmphasisBorderColor(event.emphasis, config),
    textColor: 'black'
  }))

  const handleDateClick = (arg: DateClickArg) => {
    // Format: YYYY-MM-DD
    const dateStr = arg.dateStr
    setSelectedDate(arg.date)
    onDateClick(dateStr)
  }

  const dayCellClassNames = (arg: any) => {
    const cellDate = arg.date
    const selected = selectedDate &&
      cellDate.getFullYear() === selectedDate.getFullYear() &&
      cellDate.getMonth() === selectedDate.getMonth() &&
      cellDate.getDate() === selectedDate.getDate()

    return selected ? ['selected-date'] : []
  }

  const handleEventClick = (clickInfo: any) => {
    // Open the source file where the event is written
    const file = clickInfo.event.extendedProps.file
    if (file) {
      onEventClick(file)
    }
  }

  const renderEventContent = (eventInfo: EventContentArg) => {
    const { event, timeText } = eventInfo
    const todo = event.extendedProps.todo
    const emphasis = event.extendedProps.emphasis
    const titleColor = getEmphasisTextColor(emphasis, config)

    return (
      <div style={{
        padding: '2px 4px',
        overflow: 'hidden',
        textOverflow: 'ellipsis',
        whiteSpace: 'nowrap',
        color: 'black'
      }}>
        <span style={{ marginRight: '4px', fontWeight: 'bold' }}>{timeText}</span>
        {todo && <span style={{ marginRight: '4px', fontWeight: 'bold' }}>[{todo}]</span>}
        <span style={{ color: titleColor || 'black' }}>{event.title}</span>
      </div>
    )
  }

  // Custom date cell content - show m/d format with holiday name if applicable
  const dayCellContent = (arg: any) => {
    const date = arg.date
    const month = date.getMonth() + 1
    const day = date.getDate()
    const year = date.getFullYear()
    const dateStr = `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`
    const holidayName = holidayMap.get(dateStr)

    return (
      <div style={{ display: 'flex', alignItems: 'center', gap: '4px', width: '100%' }}>
        <span>{month}/{day}</span>
        {holidayName && (
          <span style={{
            color: '#d32f2f',
            fontWeight: '500'
          }}>
            {holidayName}
          </span>
        )}
      </div>
    )
  }

  // Add visual distinction for dates with/without daily files (no date manipulation)
  const dayCellDidMount = (arg: any) => {
    const date = arg.date
    const year = date.getFullYear()
    const month = String(date.getMonth() + 1).padStart(2, '0')
    const day = String(date.getDate()).padStart(2, '0')
    const dateStr = `${year}-${month}-${day}`
    const hasDailyFile = dailyDates.includes(dateStr)

    // Check if this is today
    const today = new Date()
    const isToday = date.getDate() === today.getDate() &&
                    date.getMonth() === today.getMonth() &&
                    date.getFullYear() === today.getFullYear()

    // Add visual distinction for dates with/without daily files
    if (hasDailyFile) {
      arg.el.style.backgroundColor = '#fffacd'  // Light yellow background for cells with files
    } else {
      arg.el.style.backgroundColor = '#f9f9f9'  // Light gray background for cells without files
    }

    // Highlight today's cell
    if (isToday) {
      arg.el.style.backgroundColor = '#e3f2fd'  // Light blue background for today
      arg.el.style.border = '2px solid #2196f3'  // Blue border for today
    }
  }

  return (
    <div style={{ height: isFullscreen ? '100vh' : 'calc(100vh - 100px)' }}>
      <FullCalendar
        key={config?.dayMaxEvents || 3}  // Force re-render when dayMaxEvents changes
        ref={calendarRef}
        plugins={[
          dayGridPlugin,
          timeGridPlugin,
          interactionPlugin,
          multiMonthPlugin
        ]}
        initialView="dayGridMonth"
        headerToolbar={isFullscreen ? false : {
          left: 'prev,next today',
          center: 'title',
          right: 'multiMonthYear,dayGridMonth,timeGridWeek,timeGridDay'
        }}
        events={formattedEvents}
        dateClick={handleDateClick}
        eventClick={handleEventClick}
        eventContent={renderEventContent}
        dayCellContent={dayCellContent}
        dayCellClassNames={dayCellClassNames}
        dayCellDidMount={dayCellDidMount}
        datesSet={handleDatesSet}
        height="100%"
        editable={false}
        selectable={true}
        selectMirror={true}
        fixedWeekCount={false}
        dayMaxEvents={config?.dayMaxEvents || 3}
        weekends={true}
        displayEventTime={true}
        displayEventEnd={false}
        eventTimeFormat={{
          hour: 'numeric',
          minute: '2-digit',
          meridiem: 'short'
        }}
        locale={config?.locale === 'ko' ? koLocale : undefined}
        moreLinkText={(num) => `+${num} ${config?.translations?.more || 'more'}`}
      />
    </div>
  )
}

// Helper functions for emphasis coloring
function getEmphasisBackgroundColor(
  emphasis: string | undefined,
  config: Config | null
): string {
  if (!emphasis || !config) return '#e0e0e0'

  const colorConfig = config.emphasisColors.find(c => c.marker === emphasis)
  if (colorConfig?.background) {
    return colorConfig.background
  }

  // Default colors based on marker
  if (emphasis === '!!!') return 'yellow'
  if (emphasis === '!!') return '#3788d8'
  if (emphasis === '!') return '#3788d8'

  return '#3788d8'
}

function getEmphasisBorderColor(
  emphasis: string | undefined,
  config: Config | null
): string {
  if (!emphasis || !config) return '#999999'

  const colorConfig = config.emphasisColors.find(c => c.marker === emphasis)
  if (colorConfig?.foreground) {
    return colorConfig.foreground
  }

  // Default colors based on marker
  if (emphasis === '!!!') return 'red'
  if (emphasis === '!!') return 'red'
  if (emphasis === '!') return 'orange'

  return '#3788d8'
}

function getEmphasisTextColor(
  emphasis: string | undefined,
  config: Config | null
): string {
  if (!emphasis || !config) return '#000000'

  const colorConfig = config.emphasisColors.find(c => c.marker === emphasis)
  if (colorConfig?.foreground) {
    return colorConfig.foreground
  }

  // Default colors based on marker
  if (emphasis === '!!!') return 'red'
  if (emphasis === '!!') return 'red'
  if (emphasis === '!') return 'orange'

  return '#ffffff'
}
