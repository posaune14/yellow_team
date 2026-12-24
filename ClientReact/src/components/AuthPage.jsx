import { useEffect } from 'react'
import { Navigate, useNavigate } from 'react-router-dom'
import { Paper, Title } from '@mantine/core'
import { api, session } from '../api'
import AsyncForm from './AsyncForm'
import Brand from './Brand'

/** The shared layout and logic of sign-in and sign-up. */
export default function AuthPage({ title, submitLabel, path, prepare = (values) => values, footer, children }) {
  const navigate = useNavigate()

  useEffect(() => {
    document.title = `${title} | PantryLink`
  }, [title])

  if (session.exists()) return <Navigate to="/dashboard" replace />

  const submit = async (values) => {
    const { token } = await api('POST', path, prepare(values))
    session.start(token)
    navigate('/dashboard', { replace: true })
  }

  return (
    <main className="pl-auth">
      <Brand />
      <Paper className="pl-auth-card" p={{ base: 'lg', sm: 'xl' }} radius="lg" withBorder>
        <Title order={1} fz={28} mb="lg">{title}</Title>
        <AsyncForm submitLabel={submitLabel} onSubmit={submit}>{children}</AsyncForm>
      </Paper>
      {footer}
    </main>
  )
}
