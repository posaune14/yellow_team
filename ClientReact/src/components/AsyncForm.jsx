import { useState } from 'react'
import { Alert, Button, Stack } from '@mantine/core'

/** A form that shows a loading button while onSubmit runs, and any error it throws. */
export default function AsyncForm({ submitLabel, onSubmit, children }) {
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  const submit = async (event) => {
    event.preventDefault()
    const values = Object.fromEntries(new FormData(event.currentTarget))
    setBusy(true)
    setError('')
    try {
      await onSubmit(values)
    } catch (e) {
      setError(e.message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <form onSubmit={submit}>
      <Stack gap="md">
        {children}
        {error && <Alert color="red" role="alert">{error}</Alert>}
        <Button type="submit" size="md" loading={busy}>{submitLabel}</Button>
      </Stack>
    </form>
  )
}
