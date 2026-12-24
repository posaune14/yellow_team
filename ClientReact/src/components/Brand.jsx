import { Link } from 'react-router-dom'
import logo from '../assets/web/logo.png'

export default function Brand() {
  return (
    <Link to="/" className="pl-brand">
      <img src={logo} alt="" />
      PantryLink
    </Link>
  )
}
